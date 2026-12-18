
from pathlib import Path

import librosa
import numpy as np
import timm
import torch
import torch.nn as nn


BASE_DIR = Path(__file__).resolve().parent
MODEL_PATH = BASE_DIR / "models" / "tb_classifier.pth"

SR = 16000
CROP = 0.5
N_MELS = 224
FMAX = 8000

DEVICE = torch.device("cpu")


class TemporalShift(nn.Module):
    def __init__(self, channels, shift_div=8):
        super().__init__()
        self.fold = channels // shift_div

    def forward(self, x):
        batch, channels, time, freq = x.size()
        t = x.permute(0, 2, 1, 3).contiguous()
        out = torch.zeros_like(t)

        out[:, :-1, :self.fold, :] = t[:, 1:, :self.fold, :]
        out[:, 1:, self.fold:2*self.fold, :] = (
            t[:, :-1, self.fold:2*self.fold, :]
        )
        out[:, :, 2*self.fold:, :] = t[:, :, 2*self.fold:, :]

        return out.permute(0, 2, 1, 3)


class Res2TSMBlock(nn.Module):
    def __init__(self, channels, scale=4, shift_div=8):
        super().__init__()

        assert channels % scale == 0

        self.scale = scale
        self.width = channels // scale
        self.temporal_shift = TemporalShift(channels, shift_div)

        self.convs = nn.ModuleList([
            nn.Conv2d(
                self.width,
                self.width,
                kernel_size=(3, 1),
                padding=(1, 0),
                groups=self.width,
                bias=False,
            )
            for _ in range(scale - 1)
        ])

        self.bn = nn.BatchNorm2d(channels)
        self.act = nn.ReLU(inplace=True)

    def forward(self, x):
        x = self.temporal_shift(x)
        splits = torch.split(x, self.width, dim=1)

        y = splits[0]
        outputs = [y]

        for i in range(1, self.scale):
            part = splits[i] + y
            part = self.convs[i - 1](part)
            y = part
            outputs.append(part)

        out = torch.cat(outputs, dim=1)
        return self.act(self.bn(out))


class MobileNetV4_Res2TSM(nn.Module):
    def __init__(
        self,
        model_key,
        scale=4,
        shift_div=8,
        dropout=0.3,
    ):
        super().__init__()

        self.backbone = timm.create_model(
            model_key,
            pretrained=False,
            features_only=True,
        )

        channels = self.backbone.feature_info.channels()[-1]

        self.res2tsm = Res2TSMBlock(
            channels,
            scale=scale,
            shift_div=shift_div,
        )

        self.global_pool = nn.AdaptiveAvgPool2d((1, 1))

        self.fc = nn.Sequential(
            nn.Dropout(dropout),
            nn.Linear(channels, 1),
            nn.Sigmoid(),
        )

    def forward(self, x):
        features = self.backbone(x)[-1]
        features = self.res2tsm(features)
        output = self.global_pool(features).view(
            features.size(0), -1
        )
        return self.fc(output).squeeze(1)


def load_tb_model():
    if not MODEL_PATH.exists():
        raise FileNotFoundError(
            f"TB model checkpoint not found: {MODEL_PATH}"
        )

    model = MobileNetV4_Res2TSM(
        "mobilenetv4_conv_blur_medium"
    )

    weights = torch.load(
        MODEL_PATH,
        map_location=DEVICE,
        weights_only=True,
    )

    model.load_state_dict(weights, strict=True)
    model.to(DEVICE)
    model.eval()

    return model


def preprocess_tb_audio(audio_path):
    audio, _ = librosa.load(
        str(audio_path),
        sr=SR,
        mono=True,
    )

    if len(audio) == 0:
        raise ValueError("Audio file is empty.")

    audio, _ = librosa.effects.trim(
        audio,
        top_db=20,
    )

    target_length = int(SR * CROP)

    if len(audio) >= target_length:
        energy = np.convolve(
            audio ** 2,
            np.ones(target_length),
            mode="valid",
        )

        start = int(np.argmax(energy))
        segment = audio[start:start + target_length]

    else:
        segment = np.zeros(
            target_length,
            dtype=np.float32,
        )
        segment[:len(audio)] = audio

    mel = librosa.feature.melspectrogram(
        y=segment,
        sr=SR,
        n_mels=N_MELS,
        fmax=FMAX,
        hop_length=512,
        win_length=2048,
    )

    mel_db = librosa.power_to_db(
        mel,
        ref=np.max,
    )

    target_shape = (224, 224)

    if mel_db.shape != target_shape:
        from scipy.ndimage import zoom

        factors = (
            target_shape[0] / mel_db.shape[0],
            target_shape[1] / mel_db.shape[1],
        )

        resized = zoom(
            mel_db,
            factors,
            order=1,
        )
    else:
        resized = mel_db

    value_range = np.ptp(resized)

    if value_range > 0:
        normalized = (
            resized - resized.min()
        ) / value_range
    else:
        normalized = np.zeros_like(resized)

    rgb = np.stack([normalized] * 3, axis=0)

    return torch.from_numpy(
        rgb.astype(np.float32)
    ).unsqueeze(0)


TB_MODEL = None
TB_MODEL_ERROR = None

try:
    TB_MODEL = load_tb_model()
    print("TB screening model loaded successfully.")

except Exception as exc:
    TB_MODEL_ERROR = str(exc)
    print(f"TB screening model failed to load: {exc}")


def predict_tb(audio_path):
    if TB_MODEL is None:
        raise RuntimeError(
            f"TB model unavailable: {TB_MODEL_ERROR}"
        )

    input_tensor = preprocess_tb_audio(audio_path)
    input_tensor = input_tensor.to(DEVICE)

    with torch.no_grad():
        output = TB_MODEL(input_tensor)

    score = float(output.item())

    if not np.isfinite(score):
        raise RuntimeError("TB model returned an invalid score.")

    return {
        "experimental_score": score,
        "model_status": "experimental",
        "message": (
            "Research screening score only. "
            "This result is not a TB diagnosis."
        ),
    }
