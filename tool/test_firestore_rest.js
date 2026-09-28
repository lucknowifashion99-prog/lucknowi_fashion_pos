const https = require('https');
const readline = require('readline');

const API_KEY =
  'AIzaSyBeifA3-WwWyuhgxTKkGB5Xzz4VzDHiN-k';

const EMAIL =
  'adi@lucknowifashion.app';

const PROJECT_ID =
  'lucknowi-fashion-pos';

const DATABASE_ID =
  '(default)';

const rl = readline.createInterface({
  input: process.stdin,
  output: process.stdout,
});

function ask(question) {
  return new Promise((resolve) => {
    rl.question(question, resolve);
  });
}

function requestJson(options, body = null) {
  return new Promise((resolve, reject) => {
    const req = https.request(options, (res) => {
      let data = '';

      res.on('data', (chunk) => {
        data += chunk;
      });

      res.on('end', () => {
        try {
          resolve({
            status: res.statusCode,
            data: JSON.parse(data),
          });
        } catch (_) {
          resolve({
            status: res.statusCode,
            data,
          });
        }
      });
    });

    req.on('error', reject);

    if (body) {
      req.write(body);
    }

    req.end();
  });
}

async function main() {
  try {
    console.log('');
    console.log('======================================');
    console.log(' Lucknowi Fashion POS');
    console.log(' Windows Firestore REST Test');
    console.log('======================================');
    console.log('');

    const password = await ask(
      'Enter Firebase password: '
    );

    // ==========================================
    // 1. FIREBASE REST LOGIN
    // ==========================================

    const loginBody = JSON.stringify({
      email: EMAIL,
      password: password,
      returnSecureToken: true,
    });

    const loginResult = await requestJson(
      {
        hostname: 'identitytoolkit.googleapis.com',
        path:
          `/v1/accounts:signInWithPassword?key=${API_KEY}`,
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(loginBody),
        },
      },
      loginBody
    );

    console.log('');
    console.log(
      'Firebase Login HTTP:',
      loginResult.status
    );

    if (loginResult.status !== 200) {
      console.log(
        '❌ Firebase login failed:',
        loginResult.data?.error?.message ||
          'Unknown error'
      );

      rl.close();
      return;
    }

    // ==========================================
    // GET UID + TOKEN FROM LOGIN RESPONSE
    // ==========================================

    const idToken =
      loginResult.data.idToken;

    const UID =
      loginResult.data.localId;

    const refreshToken =
      loginResult.data.refreshToken;

    console.log('✅ Firebase REST login successful');

    console.log('');
    console.log('Firebase UID:', UID);
    console.log('Email:', loginResult.data.email);

    if (!idToken || !UID) {
      console.log('');
      console.log(
        '❌ Firebase login response does not contain UID/token.'
      );

      rl.close();
      return;
    }

    // ==========================================
    // 2. FIRESTORE READ users/{UID}
    // ==========================================

    const firestorePath =
      `/v1/projects/${PROJECT_ID}` +
      `/databases/${DATABASE_ID}` +
      `/documents/users/${UID}`;

    console.log('');
    console.log('Firestore document:');
    console.log(`users/${UID}`);

    const firestoreResult = await requestJson({
      hostname: 'firestore.googleapis.com',
      path: firestorePath,
      method: 'GET',
      headers: {
        Authorization: `Bearer ${idToken}`,
      },
    });

    console.log('');
    console.log(
      'Firestore HTTP:',
      firestoreResult.status
    );

    // ==========================================
    // SUCCESS
    // ==========================================

    if (firestoreResult.status === 200) {
      console.log('');
      console.log('======================================');
      console.log('✅ FIRESTORE REST READ SUCCESS');
      console.log('======================================');

      const fields =
        firestoreResult.data?.fields || {};

      console.log('');
      console.log(
        'User document fields:'
      );

      console.log(
        Object.keys(fields).join(', ')
      );

      console.log('');

      // Show important fields if available
      if (fields.uid?.stringValue) {
        console.log(
          'UID:',
          fields.uid.stringValue
        );
      }

      if (fields.shopId?.stringValue) {
        console.log(
          'Shop ID:',
          fields.shopId.stringValue
        );
      }

      if (fields.role?.stringValue) {
        console.log(
          'Role:',
          fields.role.stringValue
        );
      }

      if (fields.isActive?.booleanValue !== undefined) {
        console.log(
          'Active:',
          fields.isActive.booleanValue
        );
      }

      console.log('');
      console.log(
        '🎉 Windows can authenticate and read Firestore.'
      );

      console.log('');
      console.log(
        'Next step: Windows Cloud Sync can be connected.'
      );

    } else {
      // ==========================================
      // FAILURE
      // ==========================================

      console.log('');
      console.log('======================================');
      console.log('❌ FIRESTORE READ FAILED');
      console.log('======================================');

      console.log('');

      console.log(
        firestoreResult.data?.error?.message ||
          JSON.stringify(
            firestoreResult.data,
            null,
            2
          )
      );

      console.log('');
      console.log(
        'UID used for Firestore:',
        UID
      );

      console.log('');
      console.log(
        'Token was received:',
        idToken ? 'YES' : 'NO'
      );
    }

  } catch (error) {
    console.log('');
    console.log(
      '❌ ERROR:',
      error.message
    );
  } finally {
    rl.close();
  }
}

main();