from flask import Flask, request, jsonify, Response, send_file
from flaskext.mysql import MySQL
from pymongo import MongoClient
from pymongo.server_api import ServerApi
from gridfs import GridFS
from openai import OpenAI
import base64
from PIL import Image
import io
from bson import ObjectId 
from io import BytesIO 
from elevenlabs.client import ElevenLabs
import logging
from datetime import datetime, timedelta

app = Flask(__name__)
app.config['SEND_FILE_MAX_AGE_DEFAULT'] = 0


# ----- CONECTARE LA MYSQL -----
mysql = MySQL()
app.config['MYSQL_DATABASE_USER'] = 'root'
app.config['MYSQL_DATABASE_PASSWORD'] = 'root'
app.config['MYSQL_DATABASE_DB'] = 'users'
app.config['MYSQL_DATABASE_HOST'] = 'localhost'
mysql.init_app(app)

conn = mysql.connect()
cursor =conn.cursor()
# ----------------------------


cursor.execute("SELECT * from user_auth")
data = cursor.fetchone()
print(data)


# ----- CONECTARE LA MONGODB -----
mongo_uri = "MONGO_URI"
clientMD = MongoClient(mongo_uri, server_api=ServerApi('1'))
db = clientMD.get_database("BookApp")
collection = db.get_collection("Books")
collectionUsers = db.get_collection("Users")
# -------------------------------


# ----- INITIALIZARE GRIDFS -----
fs = GridFS(db)
# -----------------------------


client = OpenAI(
  api_key="OPEN_API_KEY ",
)

@app.route('/api/generate-audio', methods=['POST'])
def generate_audio_for_book():
    try:
        data = request.get_json()
        username = data.get('username')
        voice_id = data.get('voice_id')
        book_id = data.get('book_id')

        if not username or not voice_id or not book_id:
            return jsonify({'error': 'Missing required fields'}), 400

        user = collectionUsers.find_one({'username': username})
        if not user:
            return jsonify({'error': 'User not found'}), 404

        book = collection.find_one({'_id': ObjectId(book_id)}, {'title': 1, 'text': 1})
        if not book:
            return jsonify({'error': 'Book not found'}), 404
        book_title = book.get('title', 'Unknown Book')
        print('book_title:', book_title)

        if 'text' not in book or not isinstance(book['text'], list):
            return jsonify({'error': 'Book text is not in the correct format'}), 400

        
        client = ElevenLabs(api_key="ELEVEN_LABS_KEY")
        audio_ids = []  
        for index, page_text in enumerate(book['text']):
            print(f"Generating audio for page {index + 1}...")
            print("index:", index)
            print("page_text:", page_text)

            audio_generator = client.text_to_speech.convert(
                text=page_text,
                voice_id=voice_id,
                model_id="eleven_multilingual_v2",
                output_format="mp3_44100_128",
            )
            print('audio:', audio)
            print('audio type:', type(audio))

            audio_data = b""
            for chunk in audio_generator:
                audio_data += chunk
            print('audio_data:', audio_data)
            print('audio_data type:', type(audio_data))

            audio_file_id = fs.put(audio_data, filename=f"{book_title}_page_{index + 1}_{voice_id}.mp3")
            audio_ids.append(str(audio_file_id)) 

        book_entry = {
            'book_id': str(book['_id']),
            'audio': audio_ids
        }

        if 'books' not in user:
            collectionUsers.update_one(
                {'username': username},
                {'$set': {'books': [book_entry]}}
            )
        else:
            collectionUsers.update_one(
                {'username': username},
                {'$push': {'books': book_entry}}
            )

        return jsonify({'message': 'Audio generated and stored successfully', 'audio_ids': audio_ids}), 200

    except Exception as e:
        print(f"Error generating audio for book: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/generate-audio-for-all-books', methods=['POST'])
def generate_audio_for_all_books():
    try:
        data = request.get_json()
        username = data.get('username')

        if not username:
            return jsonify({'error': 'Missing required fields'}), 400

        user = collectionUsers.find_one({'username': username})
        if not user:
            return jsonify({'error': 'User not found'}), 404

        voice_data = user.get('voice')
        if not voice_data or not voice_data.get('id'):
            return jsonify({'error': 'No voice_id saved for this user'}), 400
        voice_id = voice_data['id']

        books = list(collection.find({}, {'title': 1, 'text': 1}))
        if not books:
            return jsonify({'error': 'No books found'}), 404

        client = ElevenLabs(api_key="ELEVEN_LABS_KEY")
        all_audio_ids = {}

        for book in books:
            book_id = str(book['_id'])
            book_title = book.get('title', 'Unknown Book')
            book_text = book.get('text', [])
            if not isinstance(book_text, list) or not book_text:
                continue

            audio_ids = []
            old_audio_ids = book.get('audio', [])
            for audio_id in old_audio_ids:
                try:
                    fs.delete(ObjectId(audio_id))
                except Exception as e:
                    print(f"Could not delete old audio {audio_id}: {e}")

            for index, page_text in enumerate(book_text):
                print(f"Generating audio for book '{book_title}', page {index + 1}...")
                audio_generator = client.text_to_speech.convert(
                    text=page_text,
                    voice_id=voice_id,
                    model_id="eleven_multilingual_v2",
                    output_format="mp3_44100_128",
                )
                audio_data = b""
                for chunk in audio_generator:
                    audio_data += chunk
                audio_file_id = fs.put(audio_data, filename=f"{book_title}_page_{index + 1}_{voice_id}.mp3")
                audio_ids.append(str(audio_file_id))

            book_entry = {
                'book_id': book_id,
                'audio': audio_ids
            }
            if 'books' not in user:
                collectionUsers.update_one(
                    {'username': username},
                    {'$set': {'books': [book_entry]}}
                )
                user['books'] = [book_entry]
            else:
                found = False
                for i, b in enumerate(user['books']):
                    if b['book_id'] == book_id:
                        user['books'][i] = book_entry
                        found = True
                        break
                if not found:
                    user['books'].append(book_entry)
                collectionUsers.update_one(
                    {'username': username},
                    {'$set': {'books': user['books']}}
                )
            all_audio_ids[book_id] = audio_ids

        return jsonify({'message': 'Audio generated for all books', 'audio_ids': all_audio_ids}), 200

    except Exception as e:
        print(f"Error generating audio for all books: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/save-user-voice', methods=['POST'])
def save_voice():
    try:
        data = request.get_json()
        username = data.get('username')
        voice_name = data.get('voice_name')
        voice_id = data.get('voice_id')  

        if not username or not voice_name or not voice_id:
            return jsonify({'error': 'Missing required fields'}), 400

        user = collectionUsers.find_one({'username': username})
        if not user:
            return jsonify({'error': 'User not found'}), 404

        voice_data = {
            'name': voice_name,
            'id': voice_id
        }
        collectionUsers.update_one(
            {'username': username},
            {'$set': {'voice': voice_data}}
        )



        return jsonify({'message': 'Voice saved successfully'}), 201
    except Exception as e:
        print(f"Error saving voice: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/get-user-voice', methods=['POST'])
def get_user_voice():
    try:
        data = request.get_json()
        username = data.get('username')

        if not username:
            return jsonify({'error': 'Missing username'}), 400

        user = collectionUsers.find_one({'username': username})
        if not user:
            return jsonify({'error': 'User not found'}), 404

        return jsonify({'voice': user.get('voice')}), 200
    except Exception as e:
        print(f"Error fetching user voice: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/delete-user-voice', methods=['POST'])
def delete_user_voice():
    try:
        data = request.get_json()
        username = data.get('username')

        if not username:
            return jsonify({'error': 'Missing username'}), 400

        user = collectionUsers.find_one({'username': username})
        if not user:
            return jsonify({'error': 'User not found'}), 404

        voiceId = user.get('voice', {}).get('id')
        print('voiceId:', voiceId)
        collectionUsers.update_one(
            {'username': username},
            {'$unset': {'voice': ''}}
        )

        return jsonify({'voice_id' : voiceId}), 200
    except Exception as e:
        print(f"Error deleting voice: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/generate-audio-by-title', methods=['POST'])
def generate_audio_by_title():
    print("in generate_audio_by_title")
    try:
        data = request.get_json()
        book_title = data.get('title')

        if not book_title:
            return jsonify({'error': 'Book title is required'}), 400

        book = collection.find_one({'title': book_title}, {'title': 1, 'text': 1})
        if not book:
            return jsonify({'error': 'Book not found'}), 404

        if 'text' not in book or not isinstance(book['text'], list):
            return jsonify({'error': 'Book text is not in the correct format'}), 400

        audio_ids = []  
        for index, page_text in enumerate(book['text']):
            print(f"Generating audio for page {index + 1}...")

            with client.audio.speech.with_streaming_response.create(
                model="gpt-4o-mini-tts",
                input=page_text,
                voice="sage",
                instructions="Read with a Romanian accent and with a playful, expressive, clear and not robotic voice."
            ) as response:
                audio_data = response.read()  
                audio_file_id = fs.put(audio_data, filename=f"{book_title}_page_{index + 1}.mp3")
                audio_ids.append(str(audio_file_id)) 

        collection.update_one(
            {'_id': book['_id']},
            {'$set': {'audio': audio_ids}}
        )

        return jsonify({'message': 'Audio generated and stored successfully', 'audio_ids': audio_ids}), 200

    except Exception as e:
        print(f"Error generating audio for book: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/register/mysql', methods=['POST'])
def register_user():
    print('in register_user mysql')
    try:
        data = request.get_json()
        email = data.get('email')
        username = data.get('username')
        salt = data.get('salt')
        hashedPassword = data.get('hashed_password')

        cursor.execute("SELECT * FROM user_auth WHERE email = %s OR username = %s", (email, username))
        existing_user = cursor.fetchone()
        if existing_user:
            print("User already exists")
            return jsonify({'error': 'User already exists'}), 400

        cursor.execute("INSERT INTO user_auth (email, username, salt, password_hash) VALUES (%s, %s, %s, %s)", (email, username, salt, hashedPassword))
        
        conn.commit()

        return jsonify({'message': 'User registered successfully'}), 201
    

    except Exception as e:
        print(f"Error in register_user: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/register/mongodb', methods=['POST'])
def register_user_mongodb():
    print('in register_user mongodb')
    try:
        data = request.get_json()
        username = data.get('username')

        if not username:
            return jsonify({'error': 'Missing required fields'}), 400

        user_document = {
            'username': username,
            'favorites': [],
            'statistics': {
                'total_books_read_this_week': {
                    'count': 0,
                    'week_start_date': (datetime.now() - timedelta(days=datetime.now().weekday())).strftime('%Y-%m-%d'),
                },
                'total_books_read_last_week': {
                    'count': 0,
                    'week_start_date': (datetime.now() - timedelta(days=datetime.now().weekday() + 7)).strftime('%Y-%m-%d'),
                },
                'reading_streak': {
                    'current_streak': 0,
                    'last_streak_date': (datetime.now() - timedelta(days=1)).strftime('%Y-%m-%d'),
                    'longest_streak': 0,
                },
                'reading_time': 0,
                'pages_read': 0,
            },
        }

        collectionUsers.insert_one(user_document)

        return jsonify({'message': 'User registered successfully in MongoDB'}), 201
    except Exception as e:
        print(f"Error in register_user_mongodb: {e}")
        return jsonify({'error': str(e)}), 500
    

@app.route('/login', methods=['POST'])
def login_user():
    print('in login_user')
    try:
        data = request.get_json()
        username = data.get('username')

        cursor.execute("SELECT salt, password_hash, id, language FROM user_auth WHERE username = %s", (username,))

        user = cursor.fetchone()

        if user:
            return jsonify({
                'salt': user[0],
                'password_hash': user[1],
                'user_id': user[2],
                'language': user[3]
            }), 200
        else:
            return jsonify({'error': 'Invalid email or password'}), 401
    except Exception as e:
        print(f"Error in login_user: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/books/<book_id>/add-picture', methods=['POST'])
def add_picture_to_book(book_id):
    try:
        data = request.get_json()
        picture_path = data.get('picture_path')
        if not picture_path:
            return jsonify({'error': 'Missing picture_path'}), 400

        with open(picture_path, 'rb') as picture_file:
            picture_id = fs.put(picture_file)

        result = collection.update_one(
            {'_id': ObjectId(book_id)},
            {'$set': {'picture': picture_id}}
        )

        if result.matched_count == 0:
            return jsonify({'error': 'Book not found'}), 404

        return jsonify({'message': 'Picture added to book', 'picture:': str(picture_id)}), 200

    except Exception as e:
        return jsonify({'error': str(e)}), 500

@app.route('/api/books', methods=['POST'])
def add_book():
    try:
        picture_path = "D:\\Facultate\\An_III\\Licenta\\PyServer\\Tractoras.png"

        with open(picture_path, 'rb') as picture_file:
            picture_id = fs.put(picture_file)

        book = {
            'title': 'Despre tractorașul încăpățânat și neascultător',
            'author': 'Măriuca P.',
            'text': [
        "Dincolo de pădurea adâncă, lângă un câmp mare, se afla o fermă.\nLângă acea fermă era un hambar uriaș. În el locuiau două mașini neobișnuite. Un tractor mare și un tractoraș mic. Amândouă ajutau fermierul pe câmp cu tot ce era nevoie la fermă. Tractorul mare era puternic și înțelept. Știa exact ce și cum trebuie să facă. Micul tractoraș era un ajutor priceput, dar era neascultător, încăpățânat și uneori făcea lucrurile în felul său.",
        "Și asta nu era bine.\n\nOdată, micul tractoraș și marele tractor au mers cu fermierul pe câmp. Acesta era dincolo de pădure. Era un câmp imens și era mult de lucru pe el. Tractorul mare nu a stat degeaba și a început imediat. Micul tractoraș a ajutat și el mult. Fermierul era foarte bucuros că avea astfel de ajutoare.",
        "Când aproape terminau și munca pe câmp era aproape gata, s-a întâmplat ceva neașteptat.\n\nPoveste de culcare pentru copii - Despre tractorașul încăpățânat și neascultător\nDespre tractorașul încăpățânat și neascultător\n\nCând fermierul urca în tractorul mare, i-a alunecat piciorul. A încercat să se prindă de mașină, dar nu a reușit. A căzut direct pe pământ și s-a rănit urât.",
        "Tractorul mare a chemat imediat micul tractoraș și i-a spus: „Tractorașule, grăbește-te repede. Mergi în sat după ajutor. Nu merge prin pădure. Sunt acolo mlaștini și te vei împotmoli. Deși este mai scurt, este periculos. Eu voi aștepta aici cu fermierul. Tu ești mai rapid, așa că du-te.“",
        "Micul tractoraș s-a întors și a gonit atât de repede, încât îi ieșea praf de la roți. Lua curbele, evita animalele și apoi a ajuns la pădure. Trebuia să ocolească, dar prin pădure era mult mai scurt. Și astfel tractorașul nu a ascultat din nou și a decis după capul lui.",
        "A pornit spre pădure. Drumul i-a plăcut. Cărarea din pădure trecea repede sub roți. Copacii doar se perindau pe lângă feronstre.\n\nPână când, dintr-o dată, în fața tractorașului a apărut o mlaștină. Dar mergea atât de repede, încât nu a reușit să oprească. A intrat în ea cu toată viteza și nu s-a mai putut mișca.",
        "Nu a reușit să pornească, nu a reușit să rotească roțile, pur și simplu nimic. Singurul lucru pe care a reușit să-l facă a fost să strige după ajutor.\n\nÎntre timp, tractorul mare aștepta pe câmp cu fermierul rănit. Micul tractoraș nu se întorcea, așa că tractorul mare s-a gândit că s-a întâmplat ceva.",
        "Așadar, l-a așezat cu grijă pe fermier sub un copac din apropiere și i-a spus: „Fermierule, nu te teme, voi merge să caut ajutor și voi găsi și micul tractoraș. Așteaptă aici și nu te mișca. Aici nu ți se va întâmpla nimic.”\n\nȘi apoi a plecat. A gonit peste câmpuri și pajiști, până a ajuns la pădure. A auzit cum micul tractoraș striga după ajutor.",
        "Așa că a pornit spre el. Dar a mers cu grijă, de departe a văzut cum micul tractoraș era blocat în mlaștină. L-a prins repede și l-a scos afară.\n\nEra foarte supărat pe el, dar nu avea timp să-i spună ceva. Singurul lucru pe care a reușit să-l spună a fost: „Repede. Fermierul nostru așteaptă. Este rănit. Grăbește-te în sat!“",
        "Și astfel amândoi și-au adunat ultimele puteri și au plecat în grabă după ajutor. Au găsit un medic cu serviciul de urgență și l-au condus la fermier. Totul s-a terminat cu bine.\n\nSeara, când fermierul era deja în patul său și ambele tractoare în hambar, tractorul mare s-a aplecat spre cel mic și a spus:",
        "„Astăzi, din cauza neascultării tale, ai pus pe toată lumea în pericol. Te-ai fi putut strica definitiv în mlaștină și aș fi putut să mă împotmolesc și eu când te-am eliberat. Dacă ne-am fi împotmolit amândoi, cine ar fi salvat fermierul?“\n\n„Știu. Îmi pare foarte rău,“ a răspuns trist micul tractoraș. Tractorul mare nu a fost supărat pe el mult timp, dar micul tractoraș a înțeles deja că, dacă va fi încăpățânat și nu va asculta, mai repede sau mai târziu se va sfârși cu o tragedie."
    ],
            'description': 'Micul tractoraș încăpățânat nu ascultă de sfatul tractorului mare și se aventurează prin pădure, unde rămâne blocat în mlaștină. Prin curaj, ajutor și lecții despre ascultare, toate se termină cu bine pe fermă.',            
            'picture': picture_id,
            'filters': ["6-8 ani", "Educațional", "Prietenie"],
        }

        result = collection.insert_one(book)

        return jsonify({'message': 'Book added successfully', 'book_id': str(result.inserted_id)}), 201
    except Exception as e:
        return jsonify({'error': str(e)}), 500

@app.route('/api/books', methods=['GET'])
def get_books():
    try:
        print("Request received for /api/books")
        page = int(request.args.get('page', 1))
        limit = int(request.args.get('limit', 2))
        print(f"Page: {page}, Limit: {limit}")

        skip = (page - 1) * limit
        books = list(collection.find({}, {'text': 0}).skip(skip).limit(limit))
        for book in books:
            book['_id'] = str(book['_id'])  
            if 'picture' in book and book['picture']:
                book['picture'] = str(book['picture'])

        has_next_page = collection.count_documents({}) > skip + limit
        print(f"Books fetched: {len(books)}")

        return jsonify({
            'books': books,
            'has_next_page': has_next_page
        }), 200
    except Exception as e:
        print(f"Error in /api/books: {e}")
        return jsonify({'error': str(e)}), 500
    
@app.route('/api/book-picture/<picture_id>', methods=['GET'])
def get_book_picture(picture_id):
    try:
        grid_out = fs.get(ObjectId(picture_id))
        return send_file(
            BytesIO(grid_out.read()),
            mimetype=grid_out.content_type or 'image/jpeg',
            as_attachment=False,
            download_name=grid_out.filename or 'picture.jpg'
        )
    except Exception as e:
        print(f"Error fetching picture: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/receive-number', methods=['POST'])
def receive_number():
    data = request.get_json()
    number = data.get('number')
    number += 5
    return jsonify({'received_number': number})

saved_audio_data = None
saved_audio_file = None

@app.route('/api/update', methods=['POST'])
def update_data():
    global saved_audio_data, saved_audio_file
    file = request.files['file']
    filename = file.filename

    file.save(filename)
    saved_audio_file = filename 
    print(f"File saved as: {filename}")
    print(f"File type: {file.content_type}")

    with open(filename, 'rb') as f:
        saved_audio_data = f.read()
    print("Audio data saved in memory.")
    return jsonify({'filename': filename, 'message': 'File uploaded successfully'})

@app.route('/api/get-audio', methods=['GET'])
def get_audio():
    print("in get_audio")
    global saved_audio_data
    if saved_audio_data:
        return Response(
            saved_audio_data,
            mimetype='audio/wav',
            headers={
                'Content-Disposition': f'attachment; filename="audio.wav"'
            }
        )
    else:
        return jsonify({'error': 'No audio data available'}), 404

@app.route('/api/resize-books', methods=['POST'])
def resize_books():
    try:
        books = list(collection.find({}))
        print(f"Found {len(books)} books to resize.")

        for book in books:
            if 'picture' in book and book['picture']:
                original_image = Image.open(io.BytesIO(book['picture']))

                resized_image = original_image.resize((300, 300)) 
                buffer = io.BytesIO()
                resized_image.save(buffer, format="JPEG", quality=50) 
                buffer.seek(0)

                collection.update_one(
                    {'_id': book['_id']},
                    {'$set': {'picture': buffer.read()}}
                )
                print(f"Resized picture for book with ID: {book['_id']}")

        return jsonify({'message': 'All book pictures resized successfully'}), 200
    except Exception as e:
        print(f"Error resizing books: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/book/<book_id>', methods=['GET'])
def get_book_by_id(book_id):
    try:
        book = collection.find_one(
            {'_id': ObjectId(book_id)},
            {'title': 1, 'text': 1, 'author': 1, 'description': 1, 'picture': 1, 'pagePictures': 1}
        )
        if not book:
            return jsonify({'error': 'Book not found'}), 404

        if 'picture' in book and book['picture']:
            book['picture'] = str(book['picture'])
        if 'pagePictures' in book and book['pagePictures']:
            book['pagePictures'] = [str(pid) for pid in book['pagePictures']]

        book['_id'] = str(book['_id'])  
        return jsonify(book), 200
    except Exception as e:
        print(f"Error fetching book by ID: {e}")
        return jsonify({'error': str(e)}), 500

@app.route("/api/audio/<book_id>/<int:page_index>", methods=['GET'])
def get_audio_by_page(book_id, page_index):
    try:
        print(f"Fetching audio for book_id: {book_id}, page_index: {page_index}")
        book = collection.find_one({'_id': ObjectId(book_id)}, {'audio': 1})
        if not book:
            print("Book not found")
            return jsonify({'error': 'Book not found'}), 404

        audio_list = book.get('audio', [])
        if page_index < 0 or page_index >= len(audio_list):
            print("Invalid page index")
            return jsonify({'error': 'Invalid page index'}), 400

        audio_id = audio_list[page_index]
        print(f"Fetching audio file with ID: {audio_id}")
        audio_obj = fs.get(ObjectId(audio_id))
        print('Audio_id type:', type(audio_id))
        return send_file(
            BytesIO(audio_obj.read()),
            mimetype='audio/mpeg',
            as_attachment=False,
            download_name=f"{book_id}_page_{page_index + 1}.mp3"
        ), 200
    except Exception as e:
        print(f"Error fetching audio: {e}")
        return jsonify({'error': str(e)}), 500

@app.route("/api/custom-audio/<book_id>/<int:page_index>/<username>", methods=['GET'])
def get_custom_audio(book_id, page_index, username):
    try:
        print(f"Fetching custom audio for username: {username}, book_id: {book_id}, page_index: {page_index}")

        user = collectionUsers.find_one({'username': username})
        if not user:
            print("User not found")
            return jsonify({'error': 'User not found'}), 404

        book_entry = next((book for book in user.get('books', []) if book['book_id'] == book_id), None)
        if not book_entry:
            print("Book not found for user")
            return jsonify({'error': 'Book not found for user'}), 404

        audio_list = book_entry.get('audio', [])
        if page_index < 0 or page_index >= len(audio_list):
            print("Invalid page index")
            return jsonify({'error': 'Invalid page index'}), 400

        audio_id = audio_list[page_index]
        print(f"Fetching audio file with ID: {audio_id}")
        audio_obj = fs.get(ObjectId(audio_id))

        return send_file(
            BytesIO(audio_obj.read()),
            mimetype='audio/mpeg',
            as_attachment=False,
            download_name=f"{book_id}_page_{page_index + 1}.mp3"
        ), 200

    except Exception as e:
        print(f"Error fetching custom audio: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/all-books', methods=['GET'])
def get_all_books():
    try:
        books = list(collection.find(
            {
                'title': {'$exists': True, '$ne': ''},
                'author': {'$exists': True, '$ne': ''},
                'description': {'$exists': True, '$ne': ''},
                'picture': {'$exists': True, '$ne': None},
            },
            {'title': 1, 'author': 1, 'description': 1, 'picture': 1, 'filters': 1, 'pagePictures': 1}
        ))
        result = []
        for book in books:
            print(f"Processing book: {book.get('filters')})")
            book_dict = {
                'id': str(book['_id']),
                'title': book.get('title', ''),
                'author': book.get('author', ''),
                'description': book.get('description', ''),
                'picture': str(book.get('picture', '')),
                'filters': book.get('filters', [])
            }
            if 'pagePictures' in book and book['pagePictures']:
                book_dict['pagePictures'] = [str(pid) for pid in book['pagePictures']]
            result.append(book_dict)
        return jsonify({'books': result}), 200
    except Exception as e:
        print(f"Error in get_all_books: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/audio', methods=['GET'])
def audio():
    try:
        book_id = request.args.get('bookId')
        page_index = request.args.get('page_index', type=int)

        if not book_id or page_index is None:
            return jsonify({'error': 'Missing bookId or page_index'}), 400

        book = collection.find_one({'_id': ObjectId(book_id)}, {'audio': 1})
        if not book:
            return jsonify({'error': 'Book not found'}), 404

        audio_list = book.get('audio', [])
        if page_index < 0 or page_index >= len(audio_list):
            return jsonify({'error': 'Invalid page index'}), 400

        audio_id = audio_list[page_index]
        file = fs.get(ObjectId(audio_id))
        audio_data = base64.b64encode(file.read()).decode('utf-8')

        return jsonify({
            'audio': audio_data,
            'filename': file.filename,
            'content_type': file.content_type
        }), 200
    except Exception as e:
        print(f"Error fetching audio: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/favorite', methods=['POST'])
def update_favorite():
    try:
        data = request.get_json()
        username = data.get('username')
        book_id = data.get('bookId')
        is_loved = data.get('isLoved')
        print(f"Updating favorite for user: {username}, book_id: {book_id}, is_loved: {is_loved}")

        if not username or not book_id or is_loved is None:
            return jsonify({'error': 'Missing required fields'}), 400

        user = collectionUsers.find_one({'username': username})
        if not user:
            return jsonify({'error': 'User not found'}), 404

        if is_loved:
            collectionUsers.update_one(
                {'username': username},
                {'$addToSet': {'favorites': book_id}}
            )
        else:
            collectionUsers.update_one(
                {'username': username},
                {'$pull': {'favorites': book_id}}
            )

        return jsonify({'message': 'Favorite status updated'}), 200

    except Exception as e:
        print(f"Error updating favorite: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/user-favorites', methods=['POST'])
def get_user_favorites():
    try:
        data = request.get_json()
        username = data.get('username')
        if not username:
            return jsonify({'error': 'Username required'}), 400
        user = collectionUsers.find_one({'username': username})
        if not user:
            return jsonify({'favorites': []}), 200
        favorites = user.get('favorites', [])
        return jsonify({'favorites': favorites}), 200
    except Exception as e:
        print(f"Error fetching favorites: {e}")
        return jsonify({'favorites': []}), 200

from flask import send_file
from bson import ObjectId
from io import BytesIO

@app.route('/api/book-image/<book_id>', methods=['GET'])
def get_book_image_by_book_id(book_id):
    try:
        print(f"Fetching image for book_id: {book_id}")
        book = collection.find_one({'_id': ObjectId(book_id)}, {'picture': 1})
        print(f"Book found: {book is not None}")
        logging.info(f"Fetching image for book_id: {book_id}")
        if not book or 'picture' not in book or not book['picture']:
            logging.warning("Book or picture not found")
            return jsonify({'error': 'Book or picture not found'}), 404

        if isinstance(book['picture'], ObjectId):
            grid_out = fs.get(book['picture'])
            return send_file(
                BytesIO(grid_out.read()),
                mimetype=grid_out.content_type or 'image/jpeg',
                as_attachment=False,
                download_name=grid_out.filename or 'picture.jpg'
            )
        elif isinstance(book['picture'], (bytes, bytearray)):
            return send_file(
                BytesIO(book['picture']),
                mimetype='image/jpeg',
                as_attachment=False,
                download_name='picture.jpg'
            )
        else:
            return jsonify({'error': 'Picture format not supported'}), 400

    except Exception as e:
        print(f"Error fetching book image: {e}")
        return jsonify({'error': str(e)}), 500
    
@app.route('/api/page-image/<image_id>', methods=['GET'])
def get_page_image_by_image_id(image_id):
    try:
        from bson import ObjectId
        image = fs.find_one({'_id': ObjectId(image_id)})
        if not image:
            return jsonify({'error': 'Image not found'}), 404
        return Response(image.read(), mimetype='image/jpeg')
    except Exception as e:
        return jsonify({'error': str(e)}), 500

@app.route('/schimba-parola', methods=['POST'])
def schimba_parola():
    try:
        data = request.get_json()
        username = data.get('username')
        new_password_hash = data.get('new_password_hash')

        if not username or not new_password_hash :
            return jsonify({'error': 'Missing required fields'}), 400

        cursor.execute("SELECT id FROM user_auth WHERE username = %s", (username,))
        user = cursor.fetchone()
        if not user:
            return jsonify({'error': 'User not found'}), 404

        cursor.execute(
            "UPDATE user_auth SET password_hash = %s WHERE username = %s",
            (new_password_hash, username)
        )
        conn.commit()
        return jsonify({'message': 'Password changed successfully'}), 200

    except Exception as e:
        print(f"Error in schimba_parola: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/user-statistics', methods=['POST'])
def user_statistics():
    print("in user_statistics")
    try:
        data = request.get_json()
        print("Received data:", data)
        username = data.get('username')
        if not username:
            print("Missing username in request")
            return jsonify({'error': 'Missing username'}), 400

        user = collectionUsers.find_one({'username': username})
        print("User found:", user is not None)
        if not user:
            print("User not found in DB")
            return jsonify({'error': 'User not found'}), 404

        statistics = user.get('statistics', {})
        print("Initial statistics:", statistics)
        now = datetime.now()
        today = now.date()
        print("Today's date:", today)
        week_start_this = (today - timedelta(days=today.weekday()))
        week_start_last = week_start_this - timedelta(days=7)
        print("Week start this:", week_start_this)
        print("Week start last:", week_start_last)

        total_books_this = statistics.get('total_books_read_this_week', {})
        total_books_last = statistics.get('total_books_read_last_week', {})
        print("total_books_this:", total_books_this)
        print("total_books_last:", total_books_last)

        week_start_date_this = datetime.fromisoformat(total_books_this.get('week_start_date')).date() if total_books_this.get('week_start_date') else week_start_this
        week_start_date_last = datetime.fromisoformat(total_books_last.get('week_start_date')).date() if total_books_last.get('week_start_date') else week_start_last
        print("week_start_date_this:", week_start_date_this)
        print("week_start_date_last:", week_start_date_last)

        if week_start_date_this != week_start_this:
            print("Saptamana s-a schimbat")
            if week_start_date_this == week_start_date_last:
                print("Saptamana trecuta -> mut count-ul in last_week")
                statistics['total_books_read_last_week'] = {
                    'count': total_books_this.get('count', 0),
                    'week_start_date': week_start_last.isoformat()
                }
            else:
                print("Nu e nici saptamana trecuta -> reset last_week")
                statistics['total_books_read_last_week'] = {
                    'count': 0,
                    'week_start_date': week_start_last.isoformat()
                }
            print("Resetam saptamana curenta")
            statistics['total_books_read_this_week'] = {
                'count': 0,
                'week_start_date': week_start_this.isoformat()
            }
        else:
            print("Saptamana nu s-a schimbat, doar actualizam datele")
            print("total_books_this:", total_books_this)
            statistics['total_books_read_this_week']['week_start_date'] = week_start_this.isoformat()
            statistics['total_books_read_last_week']['week_start_date'] = week_start_last.isoformat()

        print("Processing reading streak")
        reading_streak = statistics.get('reading_streak', {})
        print("reading_streak:", reading_streak)
        last_streak_date_str = reading_streak.get('last_streak_date')
        current_streak = reading_streak.get('current_streak', 0)
        longest_streak = reading_streak.get('longest_streak', 0)
        print("last_streak_date_str:", last_streak_date_str)
        print("current_streak:", current_streak)
        print("longest_streak:", longest_streak)

        if last_streak_date_str:
            last_streak_date = datetime.fromisoformat(last_streak_date_str).date()
            print("last_streak_date:", last_streak_date)
            if last_streak_date not in [today, today - timedelta(days=1)]:
                print("Streak pierdut, verificam daca trebuie actualizat longest_streak")
                if current_streak > longest_streak:
                    print("Actualizam longest_streak")
                    longest_streak = current_streak
                print("Resetam current_streak si punem data la ieri")
                statistics['reading_streak'] = {
                    'current_streak': 0,
                    'last_streak_date': (today - timedelta(days=1)).isoformat(),
                    'longest_streak': longest_streak
                }
            else:
                print("Streak valid, doar actualizam longest_streak daca e cazul")
                statistics['reading_streak']['longest_streak'] = max(longest_streak, current_streak)
        else:
            print("Nu exista streak, initializam")
            statistics['reading_streak'] = {
                'current_streak': 0,
                'last_streak_date': (today - timedelta(days=1)).isoformat(),
                'longest_streak': 0
            }

        print("New statistics:", statistics)

        collectionUsers.update_one({'username': username}, {'$set': {'statistics': statistics}})
        print("Statistics updated in DBv user_statistics")

        return jsonify({'statistics': statistics}), 200

    except Exception as e:
        print(f"Error in user_statistics: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/update-statistics', methods=['POST'])
def update_statistics():
    try:
        data = request.get_json()
        username = data.get('username')
        timpDeCitire = data.get('timpDeCitire', 0)
        nrPagini = data.get('nrPagini', 0)
        ultimaPagina = data.get('ultimaPagina', False)

        print(f"Received update for {username}: timpDeCitire={timpDeCitire}, nrPagini={nrPagini}, ultimaPagina={ultimaPagina}")

        if not username:
            return jsonify({'error': 'Missing username'}), 400

        user = collectionUsers.find_one({'username': username})
        if not user:
            return jsonify({'error': 'User not found'}), 404

        statistics = user.get('statistics', {})
        print("Initial statistics:", statistics)

        statistics['reading_time'] = statistics.get('reading_time', 0) + timpDeCitire
        statistics['pages_read'] = statistics.get('pages_read', 0) + nrPagini

        if ultimaPagina:
            statistics['total_books_read_this_week']['count'] = statistics.get('total_books_read_this_week', {}).get('count', 0) + 1

        reading_streak = statistics.get('reading_streak', {})
        last_streak_date_str = reading_streak.get('last_streak_date')
        current_streak = reading_streak.get('current_streak', 0)
        longest_streak = reading_streak.get('longest_streak', 0)
        today = datetime.now().date()

        if last_streak_date_str:
            last_streak_date = datetime.fromisoformat(last_streak_date_str).date()
            print("last_streak_date:", last_streak_date)
            if last_streak_date == (today - timedelta(days=1)) and nrPagini > 0:
                current_streak += 1
                last_streak_date = today
                print("Streak crescut la:", current_streak) 
            elif last_streak_date == today and nrPagini > 0:
                print("Streak deja actualizat azi.")
            statistics['reading_streak'] = {
                'current_streak': current_streak,
                'last_streak_date': last_streak_date.isoformat(),
                'longest_streak': max(longest_streak, current_streak)
            }
        else:
            statistics['reading_streak'] = {
                'current_streak': 1 if nrPagini > 0 else 0,
                'last_streak_date': today.isoformat() if nrPagini > 0 else (today - timedelta(days=1)).isoformat(),
                'longest_streak': 1 if nrPagini > 0 else 0
            }

        print("Updated statistics:", statistics)
        collectionUsers.update_one({'username': username}, {'$set': {'statistics': statistics}})
        print("Statistics updated in DB")

        return jsonify({'message': 'Statistics updated successfully'}), 200

    except Exception as e:
        print(f"Error in update_statistics: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/change-language', methods=['POST'])
def change_language():
    try:
        data = request.get_json()
        username = data.get('username')
        language = data.get('language')

        if not username or not language:
            return jsonify({'error': 'Missing required fields'}), 400

        cursor.execute("SELECT id FROM user_auth WHERE username = %s", (username,))
        user = cursor.fetchone()
        if not user:
            return jsonify({'error': 'User not found'}), 404

        cursor.execute(
            "UPDATE user_auth SET language = %s WHERE username = %s",
            (language, username)
        )
        conn.commit()
        return jsonify({'message': 'Language updated successfully'}), 200

    except Exception as e:
        print(f"Error in change_language: {e}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/books/add-page-pictures', methods=['POST'])
def add_page_pictures_to_book():
    """
    This function adds page images and a new cover to a book.
    The variables book_id, page_pictures_paths, and cover_picture_path are set in the function.
    """
    print("in add_page_pictures_to_book")
    try:
        book_id = "68530acdca460bb00913da72"  
        print(f"Book ID: {book_id}")
        page_pictures_paths = [
            "D:\\Facultate\\An_III\\Licenta\\PyServer\\sinbad\\p1.png",
            "D:\\Facultate\\An_III\\Licenta\\PyServer\\sinbad\\p2.png",
            "D:\\Facultate\\An_III\\Licenta\\PyServer\\sinbad\\p3.png",
            "D:\\Facultate\\An_III\\Licenta\\PyServer\\sinbad\\p4.png",
            "D:\\Facultate\\An_III\\Licenta\\PyServer\\sinbad\\p5.png",
            "D:\\Facultate\\An_III\\Licenta\\PyServer\\sinbad\\p6.png",
            "D:\\Facultate\\An_III\\Licenta\\PyServer\\sinbad\\p7.png",
            "D:\\Facultate\\An_III\\Licenta\\PyServer\\sinbad\\p8.png",
        ] 
        cover_picture_path = "D:\\Facultate\\An_III\\Licenta\\PyServer\\sinbad\\cover.png"

        page_picture_ids = []
        for img_path in page_pictures_paths:
            with open(img_path, 'rb') as img_file:
                pic_id = fs.put(img_file)
                page_picture_ids.append(pic_id)

        with open(cover_picture_path, 'rb') as cover_file:
            cover_pic_id = fs.put(cover_file)

        result = collection.update_one(
            {'_id': ObjectId(book_id)},
            {
                '$set': {
                    'pagePictures': page_picture_ids,
                    'picture': cover_pic_id
                }
            }
        )

        if result.matched_count == 0:
            return jsonify({'error': 'Book not found'}), 404

        return jsonify({
            'message': 'Page pictures and cover updated successfully',
            'page_picture_ids': [str(pid) for pid in page_picture_ids],
            'cover_picture_id': str(cover_pic_id)
        }), 200

    except Exception as e:
        print(f"Error in add_page_pictures_to_book: {e}")
        return jsonify({'error': str(e)}), 500

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000, debug=True, threaded=True)