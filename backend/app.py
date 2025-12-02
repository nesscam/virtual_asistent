import os
import subprocess
import uuid
from flask import Flask, request
from google.cloud import speech
import datetime

# NOTE: For this code to work, you need to set up Google Cloud authentication.
# The recommended way is to set the GOOGLE_APPLICATION_CREDENTIALS environment
# variable to point to your service account key file.
# For more details, see: https://cloud.google.com/docs/authentication/getting-started

app = Flask(__name__)

# It's a good practice to have a designated upload folder
UPLOAD_FOLDER = 'uploads'
if not os.path.exists(UPLOAD_FOLDER):
    os.makedirs(UPLOAD_FOLDER)

app.config['UPLOAD_FOLDER'] = UPLOAD_FOLDER

def convert_to_wav(input_path, output_path):
    """Converts an audio file to WAV format using ffmpeg."""
    command = [
        'ffmpeg',
        '-i', input_path,
        '-acodec', 'pcm_s16le', # Corresponds to LINEAR16
        '-ar', '16000',         # 16000 Hz sample rate
        '-ac', '1',             # Mono channel
        output_path
    ]
    subprocess.run(command, check=True, stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL)

def transcribe_audio(file_path):
    """Transcribes the audio file at the given path."""
    client = speech.SpeechClient()

    with open(file_path, "rb") as audio_file:
        content = audio_file.read()

    audio = speech.RecognitionAudio(content=content)
    config = speech.RecognitionConfig(
        encoding=speech.RecognitionConfig.AudioEncoding.LINEAR16,
        sample_rate_hertz=16000,
        language_code="es-ES",
    )

    response = client.recognize(config=config, audio=audio)

    transcript = ""
    for result in response.results:
        transcript += result.alternatives[0].transcript + " "

    return transcript.strip()

def process_command(text):
    """Analyzes the transcribed text and returns a response."""
    text_lower = text.lower()

    if "hola" in text_lower:
        return "Hola, ¿en qué puedo ayudarte?"
    elif "qué hora es" in text_lower:
        now = datetime.datetime.now()
        return f"Son las {now.hour} y {now.minute} minutos."
    elif "qué día es hoy" in text_lower:
        now = datetime.datetime.now()
        return f"Hoy es {now.strftime('%A, %d de %B de %Y')}."
    elif "adiós" in text_lower:
        return "Hasta luego."
    else:
        return f"Has dicho: {text}"


@app.route('/upload', methods=['POST'])
def upload_file():
    if 'file' not in request.files:
        return 'No file part', 400
    file = request.files['file']
    if file.filename == '':
        return 'No selected file', 400
    if file:
        # Generate a unique filename to avoid overwrites
        unique_id = uuid.uuid4().hex
        m4a_path = os.path.join(app.config['UPLOAD_FOLDER'], f'{unique_id}.m4a')
        wav_path = os.path.join(app.config['UPLOAD_FOLDER'], f'{unique_id}.wav')
        file.save(m4a_path)

        try:
            # Convert and transcribe the audio
            convert_to_wav(m4a_path, wav_path)
            transcript = transcribe_audio(wav_path)

            # Process the command and get a response
            response = process_command(transcript)

            return response, 200
        except Exception as e:
            print(f"An error occurred: {e}")
            return f"Lo siento, ha ocurrido un error.", 500
        finally:
            # Clean up the audio files
            if os.path.exists(m4a_path):
                os.remove(m4a_path)
            if os.path.exists(wav_path):
                os.remove(wav_path)

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000, debug=True)
