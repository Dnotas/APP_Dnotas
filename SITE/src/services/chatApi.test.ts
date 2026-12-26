import { describe, it, expect, vi, beforeEach } from 'vitest';
import { enviarMensagemFuncionario, buscarConversasAtendimento, buscarMensagens, assumirAtendimento, finalizarConversa, marcarComoLida } from './chatApi';

describe('enviarMensagemFuncionario', () => {
  beforeEach(() => { global.fetch = vi.fn().mockResolvedValue({ ok: true, json: async () => ({ success: true }) }) as any; });

  it('manda tipo_conteudo e responde_mensagem_id no FormData', async () => {
    await enviarMensagemFuncionario({ conversaId: 'c1', funcionarioId: 'f1', funcionarioNome: 'Ana', conteudo: '[audio]', tipoConteudo: 'audio', respondeMensagemId: 'm0' });
    const chamada = (global.fetch as any).mock.calls[0];
    const body = chamada[1].body as FormData;
    expect(body.get('tipo_conteudo')).toBe('audio');
    expect(body.get('responde_mensagem_id')).toBe('m0');
  });

  it('bate na URL de send-staff com o conversa_id/funcionario_id/funcionario_nome/conteudo certos', async () => {
    await enviarMensagemFuncionario({ conversaId: 'c1', funcionarioId: 'f1', funcionarioNome: 'Ana', conteudo: 'oi' });
    const chamada = (global.fetch as any).mock.calls[0];
    expect(chamada[0]).toContain('/api/chat/messages/send-staff');
    const body = chamada[1].body as FormData;
    expect(body.get('conversa_id')).toBe('c1');
    expect(body.get('funcionario_id')).toBe('f1');
    expect(body.get('funcionario_nome')).toBe('Ana');
    expect(body.get('conteudo')).toBe('oi');
    expect(body.get('tipo_conteudo')).toBe('texto');
  });

  it('manda um Blob de áudio (sem nome, como o gravador produz) com um nome de arquivo com extensão', async () => {
    const blob = new Blob(['audio'], { type: 'audio/webm' });
    await enviarMensagemFuncionario({ conversaId: 'c1', funcionarioId: 'f1', funcionarioNome: 'Ana', conteudo: '🎤 Áudio', tipoConteudo: 'audio', arquivo: blob });
    const chamada = (global.fetch as any).mock.calls[0];
    const body = chamada[1].body as FormData;
    const anexo = body.get('arquivo') as File;
    expect(anexo.name).toMatch(/\.\w+$/);
  });

  it('mantém o nome original quando o anexo já é um File', async () => {
    const arquivo = new File(['conteudo'], 'relatorio.pdf', { type: 'application/pdf' });
    await enviarMensagemFuncionario({ conversaId: 'c1', funcionarioId: 'f1', funcionarioNome: 'Ana', conteudo: 'segue', arquivo });
    const chamada = (global.fetch as any).mock.calls[0];
    const body = chamada[1].body as FormData;
    const anexo = body.get('arquivo') as File;
    expect(anexo.name).toBe('relatorio.pdf');
  });
});

describe('buscarConversasAtendimento', () => {
  beforeEach(() => { global.fetch = vi.fn().mockResolvedValue({ ok: true, json: async () => ({ success: true, data: [] }) }) as any; });

  it('bate na URL de attendance com o filial_id', async () => {
    await buscarConversasAtendimento('f1');
    const chamada = (global.fetch as any).mock.calls[0];
    expect(chamada[0]).toContain('/api/chat/conversations/attendance/f1');
  });

  it('manda todas_filiais na query e o token no header quando informados', async () => {
    await buscarConversasAtendimento('f1', { todas_filiais: 'true' }, 'tok123');
    const chamada = (global.fetch as any).mock.calls[0];
    expect(chamada[0]).toContain('todas_filiais=true');
    expect(chamada[1].headers['Authorization']).toBe('Bearer tok123');
  });
});

describe('buscarMensagens', () => {
  beforeEach(() => { global.fetch = vi.fn().mockResolvedValue({ ok: true, json: async () => ({ success: true, data: [] }) }) as any; });

  it('bate na URL de mensagens com o conversa_id', async () => {
    await buscarMensagens('c1');
    const chamada = (global.fetch as any).mock.calls[0];
    expect(chamada[0]).toContain('/api/chat/messages/c1');
  });
});

describe('assumirAtendimento', () => {
  beforeEach(() => { global.fetch = vi.fn().mockResolvedValue({ ok: true, json: async () => ({ success: true }) }) as any; });

  it('manda funcionario_id e funcionario_nome no corpo', async () => {
    await assumirAtendimento('c1', 'f1', 'Ana');
    const chamada = (global.fetch as any).mock.calls[0];
    expect(chamada[0]).toContain('/api/chat/conversations/c1/assume');
    const corpo = JSON.parse(chamada[1].body);
    expect(corpo).toEqual({ funcionario_id: 'f1', funcionario_nome: 'Ana' });
  });
});

describe('finalizarConversa', () => {
  beforeEach(() => { global.fetch = vi.fn().mockResolvedValue({ ok: true, json: async () => ({ success: true }) }) as any; });

  it('manda funcionario_id no corpo', async () => {
    await finalizarConversa('c1', 'f1');
    const chamada = (global.fetch as any).mock.calls[0];
    expect(chamada[0]).toContain('/api/chat/conversations/c1/finalize');
    const corpo = JSON.parse(chamada[1].body);
    expect(corpo).toEqual({ funcionario_id: 'f1' });
  });
});

describe('marcarComoLida', () => {
  beforeEach(() => { global.fetch = vi.fn().mockResolvedValue({ ok: true, json: async () => ({ success: true }) }) as any; });

  it('bate na URL de read-staff com o conversa_id', async () => {
    await marcarComoLida('c1');
    const chamada = (global.fetch as any).mock.calls[0];
    expect(chamada[0]).toContain('/api/chat/messages/read-staff/c1');
  });
});
