# Local development

Install Flutter and the Android SDK or Visual Studio with Desktop development with C++. From `app`, run `flutter create --platforms=android,windows .`, then `flutter pub get` and `flutter run`. Windows builds require Windows. Backend: from `backend`, run `python -m pip install -r requirements.txt` and `python -m uvicorn main:app --reload`. The client currently uses local demo responses and is not connected to the backend. Never commit credentials.
