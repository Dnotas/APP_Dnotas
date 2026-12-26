const baseUrl = () => import.meta.env.VITE_API_URL;

function headersComToken(token?: string, extra?: Record<string, string>) {
  const headers: Record<string, string> = { ...extra };
  if (token) headers['Authorization'] = `Bearer ${token}`;
  return headers;
}

// Um Blob gravado pelo useAudioRecorder não tem nome (o FormData manda
// "blob" sem extensão), e o filtro de upload do backend rejeita arquivo sem
// extensão reconhecida — por isso o nome fixo .webm pra áudio gravado no
// navegador (ver chatFileFilter.js).
function nomeDoAnexo(arquivo: File | Blob): string {
  if (arquivo instanceof File) return arquivo.name;
  return 'audio.webm';
}

export async function buscarConversasAtendimento(filialId: string, params?: Record<string, string>, token?: string) {
  const query = params ? `?${new URLSearchParams(params).toString()}` : '';
  const response = await fetch(`${baseUrl()}/api/chat/conversations/attendance/${filialId}${query}`, {
    headers: headersComToken(token, { 'Content-Type': 'application/json' }),
  });
  return response.json();
}

export async function buscarMensagens(conversaId: string) {
  const response = await fetch(`${baseUrl()}/api/chat/messages/${conversaId}`);
  return response.json();
}

export async function enviarMensagemFuncionario({
  conversaId,
  funcionarioId,
  funcionarioNome,
  conteudo,
  tipoConteudo = 'texto',
  respondeMensagemId,
  arquivo,
  token,
}: {
  conversaId: string;
  funcionarioId: string;
  funcionarioNome: string;
  conteudo: string;
  tipoConteudo?: string;
  respondeMensagemId?: string;
  arquivo?: File | Blob;
  token?: string;
}) {
  const formData = new FormData();
  formData.append('conversa_id', conversaId);
  formData.append('funcionario_id', funcionarioId);
  formData.append('funcionario_nome', funcionarioNome);
  formData.append('conteudo', conteudo);
  formData.append('tipo_conteudo', tipoConteudo);
  if (respondeMensagemId) formData.append('responde_mensagem_id', respondeMensagemId);
  if (arquivo) formData.append('arquivo', arquivo, nomeDoAnexo(arquivo));

  const response = await fetch(`${baseUrl()}/api/chat/messages/send-staff`, {
    method: 'POST',
    body: formData,
    headers: headersComToken(token),
  });
  return response.json();
}

export async function assumirAtendimento(conversaId: string, funcionarioId: string, funcionarioNome: string, token?: string) {
  const response = await fetch(`${baseUrl()}/api/chat/conversations/${conversaId}/assume`, {
    method: 'POST',
    headers: headersComToken(token, { 'Content-Type': 'application/json' }),
    body: JSON.stringify({ funcionario_id: funcionarioId, funcionario_nome: funcionarioNome }),
  });
  return response.json();
}

export async function finalizarConversa(conversaId: string, funcionarioId: string, token?: string) {
  const response = await fetch(`${baseUrl()}/api/chat/conversations/${conversaId}/finalize`, {
    method: 'POST',
    headers: headersComToken(token, { 'Content-Type': 'application/json' }),
    body: JSON.stringify({ funcionario_id: funcionarioId }),
  });
  return response.json();
}

export async function marcarComoLida(conversaId: string, token?: string) {
  const response = await fetch(`${baseUrl()}/api/chat/messages/read-staff/${conversaId}`, {
    method: 'POST',
    headers: headersComToken(token),
  });
  return response.json();
}
