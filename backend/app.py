# app.py - Updated for OpenAI API Integration (Production Ready)
from flask import Flask, request, jsonify
from flask_cors import CORS
from openai import OpenAI
import os
from dotenv import load_dotenv
import json
import time

# Load environment variables
load_dotenv()

app = Flask(__name__)
CORS(app)

# Configure OpenAI client
client = OpenAI(api_key=os.getenv('OPENAI_API_KEY'))

@app.route('/', methods=['GET'])
def health_check():
    """Health check endpoint"""
    return jsonify({
        'status': 'healthy',
        'message': 'Memory Bank API is running',
        'version': '1.0.0'
    })

@app.route('/api/health', methods=['GET'])
def api_health():
    """API health check endpoint"""
    return jsonify({
        'status': 'healthy',
        'api': 'Memory Bank API',
        'version': '1.0.0',
        'openai_configured': bool(os.getenv('OPENAI_API_KEY'))
    })

@app.route('/api/process-memory', methods=['POST'])
def process_memory():
    """Process memory using OpenAI GPT-4o-mini"""
    try:
        # Get input data
        data = request.get_json()
        if not data or 'text' not in data:
            return jsonify({
                'error': 'Missing text field in request'
            }), 400
        
        raw_text = data['text'].strip()
        if not raw_text:
            return jsonify({
                'error': 'Text field cannot be empty'
            }), 400
        
        # Check OpenAI API key
        if not os.getenv('OPENAI_API_KEY'):
            return jsonify({
                'error': 'OpenAI API key not configured'
            }), 500
        
        # Prepare prompt for memory processing
        prompt = f"""
        Analyze this personal memory/thought and provide a structured response:

        Memory: "{raw_text}"

        Please provide:
        1. A concise summary (1-2 sentences)
        2. 2-3 relevant categories/tags
        3. Any actionable reminders or follow-ups (if applicable)

        Respond in this JSON format:
        {{
            "summary": "Brief summary here",
            "categories": ["category1", "category2"],
            "reminders": ["reminder1", "reminder2"] or []
        }}
        """
        
        # Call OpenAI API
        start_time = time.time()
        response = client.chat.completions.create(
            model="gpt-4o-mini",
            messages=[
                {"role": "system", "content": "You are a helpful assistant that processes personal memories and thoughts. Always respond with valid JSON."},
                {"role": "user", "content": prompt}
            ],
            max_tokens=300,
            temperature=0.7
        )
        
        processing_time = time.time() - start_time
        
        # Parse OpenAI response
        ai_response = response.choices[0].message.content.strip()
        
        # Try to parse JSON response
        try:
            parsed_response = json.loads(ai_response)
        except json.JSONDecodeError:
            # Fallback if OpenAI doesn't return valid JSON
            parsed_response = {
                "summary": f"Processed memory: {raw_text[:100]}...",
                "categories": ["general", "personal"],
                "reminders": []
            }
        
        # Prepare final response
        processed_memory = {
            "text": raw_text,
            "summary": parsed_response.get("summary", ""),
            "categories": parsed_response.get("categories", []),
            "reminders": parsed_response.get("reminders", []),
            "timestamp": int(time.time()),
            "processing_time_ms": int(processing_time * 1000),
            "is_processed": True
        }
        
        return jsonify({
            'success': True,
            'processed_memory': processed_memory
        })
        
    except Exception as e:
        return jsonify({
            'error': f'OpenAI API error: {str(e)}'
        }), 500
    except Exception as e:
        return jsonify({
            'error': f'Processing error: {str(e)}'
        }), 500

@app.route('/api/search', methods=['POST'])
def search_memories():
    """Search endpoint (placeholder for future database integration)"""
    try:
        data = request.get_json()
        query = data.get('query', '') if data else ''
        
        # Placeholder response
        return jsonify({
            'success': True,
            'query': query,
            'results': [],
            'message': 'Search functionality will be implemented with database integration'
        })
        
    except Exception as e:
        return jsonify({
            'error': f'Search error: {str(e)}'
        }), 500

@app.errorhandler(404)
def not_found(error):
    return jsonify({
        'error': 'Endpoint not found',
        'available_endpoints': [
            'GET /',
            'GET /api/health',
            'POST /api/process-memory',
            'POST /api/search'
        ]
    }), 404

@app.errorhandler(500)
def internal_error(error):
    return jsonify({
        'error': 'Internal server error',
        'message': 'Please try again later'
    }), 500

if __name__ == '__main__':
    port = int(os.environ.get('PORT', 5000))
    app.run(host='0.0.0.0', port=port, debug=False)