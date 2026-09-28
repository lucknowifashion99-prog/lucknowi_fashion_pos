const { initializeApp, cert } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

const serviceAccount = require('../serviceAccountKey.json');

initializeApp({
  credential: cert(serviceAccount),
});

async function main() {
  try {
    const auth = getAuth();

    const user = await auth.getUserByPhoneNumber(
      '+918400401504'
    );

    console.log('');
    console.log('Current Firebase account:');
    console.log('UID:', user.uid);
    console.log('Current Email:', user.email);

    console.log('');
    console.log('Updating email to: adi@lucknowifashion.app');

    await auth.updateUser(user.uid, {
      email: 'adi@lucknowifashion.app',
      emailVerified: true,
    });

    console.log('');
    console.log('======================================');
    console.log('✅ FIREBASE EMAIL UPDATED SUCCESSFULLY');
    console.log('======================================');
    console.log('UID remains:', user.uid);
    console.log('New Email: adi@lucknowifashion.app');
    console.log('');
  } catch (error) {
    console.log('');
    console.log('❌ ERROR:', error.message);
    console.log('');
  }
}

main();