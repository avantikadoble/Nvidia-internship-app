
import io
from pathlib import Path

import librosa
import numpy as np
import soundfile as sf
import torch
import torch.nn as nn
import torch.nn.functional as F
import torchvision


BASE_DIR = Path(__file__).resolve().parent
MODEL_PATH = BASE_DIR / "models" / "cough_detector_resnet50.pt"

SAMPLE_RATE = 16000
WINDOW_SIZE = 8000
MAX_WINDOWS = 3

DEVICE = torch.device("cpu")


# Original model wrapper from TB-testing-main/src/models.py
class ImgNet(nn.Module):
    def __init__(self, model):
        super().__init__()
        self.m = model

    def forward(self, x):
        x = x.repeat(1, 3, 1, 1)
        x = F.interpolate(
            x,
            size=(128, 128),
            mode="bilinear",
            align_corners=False
        )
        return self.m(x)


def build_model():
    model = torchvision.models.resnet50(weights=None)
    model.fc = nn.Linear(2048, 2)
    return ImgNet(model)


def load_model():
    model = build_model()

    state_dict = torch.load(
        MODEL_PATH,
        map_location=DEVICE,
        weights_only=True
    )

    model.load_state_dict(state_dict, strict=True)
    model.to(DEVICE)
    model.eval()

    return model


# Load the model once when the backend starts.
try:
    COUGH_MODEL = load_model()
    MODEL_ERROR = None
    print("Cough detection model loaded successfully.")

except Exception as error:
    COUGH_MODEL = None
    MODEL_ERROR = str(error)
    print("Cough model loading failed:", MODEL_ERROR)


# Same high-energy window selection as the original audio.py
def get_windows(audio):
    cumulative = np.cumsum(np.r_[0, audio ** 2])
    energy = (cumulative[WINDOW_SIZE:] - cumulative[:-WINDOW_SIZE]).copy()

    windows = []
    first_energy = None

    for _ in range(MAX_WINDOWS):
        if len(energy) == 0:
            break

        index = int(energy.argmax())

        if first_energy is None:
            first_energy = energy[index]
        elif energy[index] < 0.05 * first_energy:
            break

        windows.append(audio[index:index + WINDOW_SIZE])

        # Avoid selecting overlapping windows.
        energy[
            max(0, index - WINDOW_SIZE):
            index + WINDOW_SIZE
        ] = -1

    return windows


# Same log-mel preprocessing as the original audio.py
def make_logmel(audio):
    audio = audio / (np.abs(audio).max() + 1e-8)

    mel = np.log(
        librosa.feature.melspectrogram(
            y=audio,
            sr=SAMPLE_RATE,
            n_fft=512,
            hop_length=128,
            n_mels=64
        ) + 1e-6
    )

    mel = (mel - mel.mean()) / (mel.std() + 1e-6)

    return mel.astype("float32")


def predict_cough(audio_bytes):
    if COUGH_MODEL is None:
        raise RuntimeError(
            "Cough model is not loaded: " + str(MODEL_ERROR)
        )

    # Read the uploaded WAV audio.
    audio, sample_rate = sf.read(
        io.BytesIO(audio_bytes),
        dtype="float32",
        always_2d=True
    )

    # Convert stereo to mono.
    audio = audio.mean(axis=1)

    # Convert to 16 kHz if necessary.
    if sample_rate != SAMPLE_RATE:
        audio = librosa.resample(
            audio,
            orig_sr=sample_rate,
            target_sr=SAMPLE_RATE
        )

    if len(audio) < WINDOW_SIZE:
        raise ValueError(
            "Audio must be at least 0.5 seconds long."
        )

    windows = get_windows(audio)

    if not windows:
        return {
            "cough_detected": False,
            "coughs": 0,
            "probs": [],
            "message": "No suitable audio segments found."
        }

    features = []

    for window in windows:
        mel = make_logmel(window)
        features.append(mel)

    # Expected model input: (batch, 1, 64, 63)
    batch = np.stack(features, axis=0)
    tensor = torch.from_numpy(batch).unsqueeze(1).to(DEVICE)

    with torch.no_grad():
        logits = COUGH_MODEL(tensor)
        probabilities = torch.softmax(logits, dim=1)[:, 1]

    probabilities = probabilities.cpu().numpy().tolist()

    # Class 1 = cough, class 0 = non-cough.
    detected = [
        probability > 0.5
        for probability in probabilities
    ]

    cough_count = sum(detected)

    return {
        "cough_detected": cough_count > 0,
        "coughs": cough_count,
        "probs": [round(p, 4) for p in probabilities],
        "message": (
            "Cough-like audio detected."
            if cough_count > 0
            else "No cough detected in the selected audio segments."
        )
    }
