const EXTENSOES_DE_IMAGEM = ['jpg', 'jpeg', 'png', 'gif', 'webp'];

/**
 * Detecta se um nome de arquivo ou URL aponta pra uma imagem, pela extensão
 * — usado tanto na hora de enviar (decidir tipoConteudo) quanto na hora de
 * renderizar (fallback pra mensagens já salvas sem esse campo certo).
 */
export function ehImagem(nomeOuUrl: string): boolean {
  const semQuery = nomeOuUrl.split('?')[0];
  const partes = semQuery.split('.');
  if (partes.length < 2) return false;
  return EXTENSOES_DE_IMAGEM.includes(partes[partes.length - 1].toLowerCase());
}
