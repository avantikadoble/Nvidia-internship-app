# TB Cough Screening App

A Flutter and FastAPI application for cough-audio screening. Users can register, provide patient information, record or upload cough audio, and view screening results.

## Technology Stack

- Frontend: Flutter and Dart
- Backend: Python and FastAPI
- Database: PostgreSQL and SQLAlchemy
- Authentication: JWT and password hashing
- Audio model: ResNet50-based cough detection
- AI assistant: Google Gemini API

## Project Structure

- `lib/` - Flutter application
- `backend/` - FastAPI backend
- `backend/database/` - Database models, authentication and setup
- `backend/models/` - Cough detection model weights
- `backend/cough_inference.py` - Audio inference
- `android/`, `ios/`, `web/` - Flutter platform files

## Requirements

- Flutter SDK
- Python 3.10 or compatible version
- PostgreSQL
- Git and Git LFS

## Backend Setup

Open PowerShell:

1. Go to the backend folder:

   `cd backend`

2. Create a virtual environment:

   `python -m venv venv`

3. Activate it:

   `.\venv\Scripts\Activate.ps1`

4. Install dependencies:

   `pip install -r requirements.txt`

5. Create your local environment file:

   `Copy-Item .env.example .env`

6. Edit `backend/.env` and enter your own Gemini API key, JWT secret and PostgreSQL credentials.

7. Create the PostgreSQL database using your own PostgreSQL installation.

8. Start the backend from the backend folder:

   `python -m uvicorn main:app --reload --host 127.0.0.1 --port 8000`

API documentation: http://127.0.0.1:8000/docs

## Flutter Setup

From the project root:

1. Install packages:

   `flutter pub get`

2. Run the application:

   `flutter run`

For a physical phone or emulator, configure the backend URL to use the computer's reachable address instead of 127.0.0.1.

## Model Information

The current model detects cough-like audio versus non-cough audio.

**It does not diagnose tuberculosis or determine whether a person is TB-positive or TB-negative.** A separate validated TB classification model and appropriate clinical evaluation would be required for that purpose.

The model weights are stored using Git LFS.

After cloning, run:

`git lfs pull`

## Environment and Data Safety

Never commit:
- `.env` files or API keys
- Database passwords or JWT secrets
- Patient records or database backups
- Private patient audio recordings

Each collaborator must configure their own local environment and database.

## Collaboration

1. Clone the repository.
2. Install Git LFS and run `git lfs pull`.
3. Follow the setup instructions above.
4. Create a separate feature branch before making changes.
5. Submit changes through a pull request.

## Project Status

This project is under development. Model integration, testing, report generation and other features may continue to evolve.
