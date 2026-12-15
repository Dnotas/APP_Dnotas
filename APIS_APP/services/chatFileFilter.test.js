const { isArquivoChatPermitido } = require('./chatFileFilter');

test('aceita imagem e pdf (comportamento já existente)', () => {
  expect(isArquivoChatPermitido('foto.jpg', 'image/jpeg')).toBe(true);
  expect(isArquivoChatPermitido('nota.pdf', 'application/pdf')).toBe(true);
});

test('aceita audio webm gravado no navegador', () => {
  expect(isArquivoChatPermitido('audio-123.webm', 'audio/webm')).toBe(true);
});

test('aceita audio m4a gravado no app (mimetype audio/mp4, nao bate com a extensao)', () => {
  expect(isArquivoChatPermitido('audio-123.m4a', 'audio/mp4')).toBe(true);
  expect(isArquivoChatPermitido('audio-123.m4a', 'audio/x-m4a')).toBe(true);
});

test('aceita mp3 e ogg', () => {
  expect(isArquivoChatPermitido('nota.mp3', 'audio/mpeg')).toBe(true);
  expect(isArquivoChatPermitido('nota.ogg', 'audio/ogg')).toBe(true);
});

test('rejeita tipo nao permitido', () => {
  expect(isArquivoChatPermitido('virus.exe', 'application/octet-stream')).toBe(false);
});
