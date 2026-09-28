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
    console.log('================================');
    console.log(' FIREBASE USER DIAGNOSTIC');
    console.log('================================');
    console.log('UID:', user.uid);
    console.log('Email:', user.email);
    console.log('Phone:', user.phoneNumber || 'NONE');
    console.log('Disabled:', user.disabled);
    console.log('');
    console.log('Providers:');

    if (user.providerData.length === 0) {
      console.log('NONE');
    } else {
      for (const provider of user.providerData) {
        console.log(
          `- ${provider.providerId} | ${provider.email || ''}`
        );
      }
    }

    console.log('');
    console.log('User exists and can be read by Admin SDK.');
    console.log('================================');
  } catch (error) {
    console.log('');
    console.log('❌ ERROR:', error.message);
  }
}

main();