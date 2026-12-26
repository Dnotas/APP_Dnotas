const { limparCnpj, mascararCnpj } = require('./cnpj');

test('limparCnpj remove pontuação', () => {
  expect(limparCnpj('38.344.607/0001-61')).toBe('38344607000161');
  expect(limparCnpj(undefined)).toBe('');
});

test('mascararCnpj esconde o miolo', () => {
  expect(mascararCnpj('38344607000161')).toBe('38.344.***/****-61');
  expect(mascararCnpj('123')).toBe('***');
});
