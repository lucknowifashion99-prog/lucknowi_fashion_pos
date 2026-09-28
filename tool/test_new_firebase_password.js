const https = require('https');
const readline = require('readline');

const API_KEY = 'AIzaSyBeifA3-WwWyuhgxTKkGB5Xzz4VzDHiN-k';
const EMAIL = 'adi@lucknowifashion.app';

const rl = readline.createInterface({
  input: process.stdin,
  output: process.stdout,
});

function ask(question) {
  return new Promise((resolve) => {
    rl.question(question, resolve);
  });
}

async function main() {
  console.log('');
  console.log('======================================');
  console.log(' Firebase Password Direct Test');
  console.log('======================================');
  console.log('');
  console.log('Email:', EMAIL);
  console.log('');

  const password = await ask('Enter Firebase password: ');

  const body = JSON.stringify({
    email: EMAIL,
    password: password,
    returnSecureToken: true,
  });

  const options = {
    hostname: 'identitytoolkit.googleapis.com',
    path: `/v1/accounts:signInWithPassword?key=${API_KEY}`,
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Content-Length': Buffer.byteLength(body),
    },
  };

  const request = https.request(options, (response) => {
    let data = '';

    response.on('data', (chunk) => {
      data += chunk;
    });

    response.on('end', () => {
      try {
        const result = JSON.parse(data);

        console.log('');
        console.log('HTTP Status:', response.statusCode);

        if (response.statusCode === 200) {
          console.log('');
          console.log('======================================');
          console.log('✅ FIREBASE LOGIN SUCCESS');
          console.log('======================================');
          console.log('UID:', result.localId);
          console.log('Email:', result.email);
          console.log('Firebase accepted the password.');
        } else {
          console.log('');
          console.log('❌ FIREBASE LOGIN FAILED');
          console.log('Error:', result.error?.message || 'Unknown error');
        }
      } catch (e) {
        console.log('Response:', data);
      }

      rl.close();
    });
  });

  request.on('error', (error) => {
    console.log('');
    console.log('❌ Network error:', error.message);
    rl.close();
  });

  request.write(body);
  request.end();
}

main();