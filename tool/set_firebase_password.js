const { initializeApp, cert } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const readline = require('readline');

const serviceAccount = require('../serviceAccountKey.json');

initializeApp({
  credential: cert(serviceAccount),
});

const auth = getAuth();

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
  try {
    console.log('');
    console.log('======================================');
    console.log('   Lucknowi Fashion POS');
    console.log('   Firebase Password Update');
    console.log('======================================');
    console.log('');

    const email = await ask(
      'Firebase email [adi@lucknowifashion.app]: '
    );

    const password = await ask(
      'New Firebase password: '
    );

    if (!email.trim()) {
      throw new Error('Firebase email cannot be empty.');
    }

    if (!password) {
      throw new Error('Password cannot be empty.');
    }

    if (password.length < 6) {
      throw new Error('Firebase password must be at least 6 characters.');
    }

    console.log('');
    console.log('Finding existing Firebase user...');

    const user = await auth.getUserByEmail(email.trim());

    console.log('Existing Firebase user found.');
    console.log('Updating password...');

    await auth.updateUser(user.uid, {
      password: password,
    });

    console.log('');
    console.log('======================================');
    console.log('✅ PASSWORD UPDATED SUCCESSFULLY');
    console.log('======================================');
    console.log('');
    console.log('Existing Firebase account was updated.');
    console.log('UID and Firestore data were NOT deleted.');
    console.log('');
  } catch (error) {
    console.log('');
    console.log('❌ ERROR');
    console.log(error.message);
    console.log('');
  } finally {
    rl.close();
  }
}

main();