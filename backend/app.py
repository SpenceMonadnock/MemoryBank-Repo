from flask import Flask, request, jsonify
from transformers import AutoTokenizer, AutoModelForCausalLM
from sentence_transformers import SentenceTransformer
import torch
import json
import re
import sqlite3
import numpy as np
import faiss
from datetime import datetime

# TODO: pip install flask transformers torch accelerate sentence-transformers faiss-cpu
# TODO: For production, consider using Llama-3-8B-Instruct for better instruction following
# TODO: Add GPU support with CUDA if available
# TODO: For better performance, use faiss-gpu instead of faiss-cpu

app = Flask(__name__)

# Initialize models
print("Loading models...")
# Llama 3 model for text processing
MODEL_NAME = "meta-llama/Llama-3.2-1B"
tokenizer = AutoTokenizer.from_pretrained(MODEL_NAME)
model = AutoModelForCausalLM.from_pretrained(
    MODEL_NAME,
    torch_dtype=torch.float16 if torch.cuda.is_available() else torch.float32,
    device_map="auto" if torch.cuda.is_available() else None
)

# Sentence Transformer for embeddings
embedding_model = SentenceTransformer('all-MiniLM-L6-v2')  # Lightweight but effective
print("Models loaded successfully!")

# Database setup
DATABASE_PATH = 'memory_bank.db'

def init_db():
    """Initialize database with updated schema for embeddings"""
    conn = sqlite3.connect(DATABASE_PATH)
    cursor = conn.cursor()
    
    # Create memories table if it doesn't exist
    cursor.execute('''
        CREATE TABLE IF NOT EXISTS memories (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            raw_text TEXT NOT NULL,
            summary TEXT NOT NULL,
            categories TEXT NOT NULL,
            embedding BLOB,
            timestamp TEXT NOT NULL,
            reminder TEXT
        )
    ''')
    
    conn.commit()
    conn.close()

def generate_embedding(text):
    """Generate embedding for text using Sentence Transformers"""
    embedding = embedding_model.encode(text)
    return embedding.astype(np.float32)

def store_embedding_in_db(memory_id, embedding):
    """Store embedding in database"""
    conn = sqlite3.connect(DATABASE_PATH)
    cursor = conn.cursor()
    
    # Convert embedding to bytes for storage
    embedding_bytes = embedding.tobytes()
    
    cursor.execute(
        'UPDATE memories SET embedding = ? WHERE id = ?',
        (embedding_bytes, memory_id)
    )
    
    conn.commit()
    conn.close()

def load_embeddings_from_db():
    """Load all embeddings and metadata from database"""
    conn = sqlite3.connect(DATABASE_PATH)
    cursor = conn.cursor()
    
    cursor.execute('''
        SELECT id, raw_text, summary, timestamp, embedding 
        FROM memories 
        WHERE embedding IS NOT NULL
    ''')
    
    results = cursor.fetchall()
    conn.close()
    
    if not results:
        return [], []
    
    embeddings = []
    metadata = []
    
    for row in results:
        memory_id, raw_text, summary, timestamp, embedding_bytes = row
        
        if embedding_bytes:
            # Convert bytes back to numpy array
            embedding = np.frombuffer(embedding_bytes, dtype=np.float32)
            embeddings.append(embedding)
            metadata.append({
                'id': memory_id,
                'raw_text': raw_text,
                'summary': summary,
                'timestamp': timestamp
            })
    
    return np.array(embeddings), metadata

def process_with_llama(text):
    """Process text with Llama 3 to extract summary, categories, and reminders"""
    
    prompt = f"""Analyze this text and provide a structured response:

Text: "{text}"

Please provide:
1. A brief summary (1-2 sentences)
2. Categories (choose from: business_idea, task, note, meeting, reminder, other)
3. Any reminders with dates/times mentioned

Format your response as:
Summary: [your summary]
Categories: [category1, category2]
Reminder: [any date/time mentioned or "none"]
"""

    # Tokenize and generate
    inputs = tokenizer(prompt, return_tensors="pt", truncation=True, max_length=512)
    
    with torch.no_grad():
        outputs = model.generate(
            inputs.input_ids,
            max_new_tokens=200,
            temperature=0.7,
            do_sample=True,
            pad_token_id=tokenizer.eos_token_id
        )
    
    # Decode response
    response = tokenizer.decode(outputs[0], skip_special_tokens=True)
    
    # Extract the generated part (after the prompt)
    generated_text = response[len(prompt):].strip()
    
    return parse_llama_response(generated_text, text)

def parse_llama_response(response, original_text):
    """Parse Llama's response into structured JSON"""
    
    # Default values
    result = {
        "raw_text": original_text,
        "summary": "",
        "categories": [],
        "reminder": ""
    }
    
    try:
        # Extract summary
        summary_match = re.search(r"Summary:\s*(.+?)(?:\n|Categories:|$)", response, re.IGNORECASE)
        if summary_match:
            result["summary"] = summary_match.group(1).strip()
        else:
            # Fallback: use first sentence as summary
            result["summary"] = original_text[:100] + "..." if len(original_text) > 100 else original_text
        
        # Extract categories
        categories_match = re.search(r"Categories:\s*\[(.+?)\]", response, re.IGNORECASE)
        if categories_match:
            categories_str = categories_match.group(1)
            categories = [cat.strip().strip('"').strip("'") for cat in categories_str.split(",")]
            result["categories"] = categories
        else:
            # Fallback categorization
            text_lower = original_text.lower()
            if any(word in text_lower for word in ["meeting", "call", "appointment"]):
                result["categories"] = ["meeting"]
            elif any(word in text_lower for word in ["todo", "task", "need to", "should"]):
                result["categories"] = ["task"]
            elif any(word in text_lower for word in ["idea", "business", "startup"]):
                result["categories"] = ["business_idea"]
            else:
                result["categories"] = ["note"]
        
        # Extract reminders
        reminder_match = re.search(r"Reminder:\s*(.+?)(?:\n|$)", response, re.IGNORECASE)
        if reminder_match:
            reminder_text = reminder_match.group(1).strip()
            result["reminder"] = reminder_text if reminder_text.lower() != "none" else ""
        
    except Exception as e:
        print(f"Error parsing Llama response: {e}")
        # Fallback parsing
        result["summary"] = original_text[:100] + "..." if len(original_text) > 100 else original_text
        result["categories"] = ["note"]
    
    return result

@app.route('/process_input', methods=['POST'])
def process_input():
    """Process text input with Llama 3 AI analysis and store with embeddings"""
    try:
        data = request.get_json()
        
        if not data or 'text' not in data:
            return jsonify({'error': 'No text provided'}), 400
        
        input_text = data['text'].strip()
        
        if not input_text:
            return jsonify({'error': 'Empty text provided'}), 400
        
        # Process with Llama 3
        result = process_with_llama(input_text)
        
        # Generate and store embedding
        embedding = generate_embedding(input_text)
        
        # Store in database (mock for now - integrate with actual SQLite)
        # TODO: Get actual memory ID from database insertion
        memory_id = 1  # This should come from actual database insertion
        # store_embedding_in_db(memory_id, embedding)
        
        return jsonify(result)
        
    except Exception as e:
        print(f"Error processing input: {e}")
        return jsonify({'error': 'Internal server error'}), 500

@app.route('/search', methods=['POST'])
def search_memories():
    """Search memories using semantic similarity with FAISS"""
    try:
        data = request.get_json()
        
        if not data or 'query' not in data:
            return jsonify({'error': 'No query provided'}), 400
        
        query_text = data['query'].strip()
        
        if not query_text:
            return jsonify({'error': 'Empty query provided'}), 400
        
        # Generate embedding for search query
        query_embedding = generate_embedding(query_text)
        
        # Load stored embeddings from database
        stored_embeddings, metadata = load_embeddings_from_db()
        
        if len(stored_embeddings) == 0:
            return jsonify({'results': []})
        
        # Create FAISS index for similarity search
        dimension = stored_embeddings.shape[1]
        index = faiss.IndexFlatIP(dimension)  # Inner product for cosine similarity
        
        # Normalize embeddings for cosine similarity
        faiss.normalize_L2(stored_embeddings)
        faiss.normalize_L2(query_embedding.reshape(1, -1))
        
        # Add embeddings to index
        index.add(stored_embeddings)
        
        # Search for top 3 similar memories
        k = min(3, len(stored_embeddings))  # Don't search for more than available
        similarities, indices = index.search(query_embedding.reshape(1, -1), k)
        
        # Prepare results
        results = []
        for i, idx in enumerate(indices[0]):
            if similarities[0][i] > 0.1:  # Similarity threshold
                memory = metadata[idx]
                results.append({
                    'id': memory['id'],
                    'raw_text': memory['raw_text'],
                    'summary': memory['summary'],
                    'timestamp': memory['timestamp'],
                    'similarity_score': float(similarities[0][i])
                })
        
        # TODO: Add category-based grouping of results
        # TODO: Add date-based filtering options
        # TODO: Implement hybrid search (semantic + keyword)
        
        return jsonify({'results': results})
        
    except Exception as e:
        print(f"Error searching memories: {e}")
        return jsonify({'error': 'Search failed'}), 500

@app.route('/health', methods=['GET'])
def health_check():
    """Health check endpoint"""
    return jsonify({'status': 'healthy', 'model': MODEL_NAME})

if __name__ == '__main__':
    init_db()  # Initialize database on startup
    app.run(debug=True, host='0.0.0.0', port=5000)