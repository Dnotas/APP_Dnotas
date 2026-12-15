const path = require('path');

// Extensões permitidas no upload do chat (imagens, documentos e áudio)
const EXTENSOES_PERMITIDAS = /jpeg|jpg|png|gif|pdf|doc|docx|xls|xlsx|txt|webm|m4a|mp3|ogg/;

// Mimetypes de áudio que não batem textualmente com a extensão pela regex acima
// (ex: .m4a gravado no app iOS chega com mimetype audio/mp4, não "m4a")
const MIMETYPES_AUDIO_PERMITIDOS = [
  'audio/webm',
  'audio/mp4',
  'audio/x-m4a',
  'audio/mpeg',
  'audio/ogg'
];

function isArquivoChatPermitido(nomeOriginal, mimetype) {
  // nomeOriginal pode ser o nome completo do arquivo ou já a extensão (ex: ".m4a");
  // o teste por regex funciona nos dois casos.
  const extname = EXTENSOES_PERMITIDAS.test(nomeOriginal.toLowerCase());
  const mimetypeValido = EXTENSOES_PERMITIDAS.test(mimetype) || MIMETYPES_AUDIO_PERMITIDOS.includes(mimetype);

  return extname && mimetypeValido;
}

function chatUploadFileFilter(req, file, cb) {
  if (isArquivoChatPermitido(path.extname(file.originalname), file.mimetype)) {
    return cb(null, true);
  }

  cb(new Error('Tipo de arquivo não permitido'));
}

module.exports = { isArquivoChatPermitido, chatUploadFileFilter };
