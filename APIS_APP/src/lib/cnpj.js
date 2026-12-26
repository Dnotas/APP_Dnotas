function limparCnpj(valor) {
  return String(valor ?? '').replace(/\D/g, '');
}

function mascararCnpj(valor) {
  const c = limparCnpj(valor);
  if (c.length !== 14) return '***';
  return `${c.slice(0, 2)}.${c.slice(2, 5)}.***/****-${c.slice(12)}`;
}

module.exports = { limparCnpj, mascararCnpj };
