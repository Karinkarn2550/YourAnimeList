// Makes a bcrypt hash for a password, so you can paste it into an INSERT / CALL CreateAccount(...)
// (the demo accounts in Second_try.sql were made this way).
//
//   node make_password_hash.js "MyNewPassword1"
//
// The hash is different every time you run it (bcrypt adds a random salt) and every one of them
// still verifies against the same password. The password itself is never stored anywhere.
const bcrypt = require('bcrypt');

const password = process.argv[2];

if (!password) {
  console.error('Usage: node make_password_hash.js "<password>"');
  process.exit(1);
}
if (password.length < 8 || !/[A-Za-z]/.test(password) || !/\d/.test(password)) {
  console.error('Use at least 8 characters with at least one letter and one number (same rule as the website).');
  process.exit(1);
}
if (Buffer.byteLength(password, 'utf8') > 72) {
  console.error('bcrypt only reads the first 72 bytes of a password. Please use a shorter one.');
  process.exit(1);
}

bcrypt.hash(password, 10).then((hash) => {
  console.log(hash);
}).catch((err) => {
  console.error('Could not create the hash:', err.message);
  process.exit(1);
});
