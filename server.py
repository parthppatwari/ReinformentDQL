from flask import Flask, jsonify

app = Flask(__name__)

@app.route("/number")
def data():
    return jsonify({"value": 10})

app.run(port=5000)