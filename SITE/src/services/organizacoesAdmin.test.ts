import { describe, it, expect, vi, beforeEach } from 'vitest';
import { organizacoesService } from './organizacoes';

// Só cobre os métodos que falam com o backend via fetch puro (criar/atualizar
// funcionário, contagem de chamados) — os outros métodos deste serviço usam
// o cliente Supabase direto e já têm cobertura própria nos testes de tela.
describe('organizacoesService - métodos admin (fetch)', () => {
  beforeEach(() => {
    global.fetch = vi.fn() as any;
  });

  it('criarFuncionario lê o funcionário criado em data.data', async () => {
    (global.fetch as any).mockResolvedValue({
      ok: true,
      json: async () => ({ success: true, data: { id: 'f1', nome: 'Bruno' } }),
    });

    const res = await organizacoesService.criarFuncionario(
      { nome: 'Bruno', email: 'b@dn.com', senha: '123456', organizacao_id: 'org-1', role: 'operator' },
      'tok'
    );

    expect(res.success).toBe(true);
    expect(res.funcionario).toEqual({ id: 'f1', nome: 'Bruno' });
  });

  it('atualizarFuncionario lê o funcionário atualizado em data.data', async () => {
    (global.fetch as any).mockResolvedValue({
      ok: true,
      json: async () => ({ success: true, data: { id: 'f1', ativo: false } }),
    });

    const res = await organizacoesService.atualizarFuncionario('f1', { ativo: false }, 'tok');

    expect(res.success).toBe(true);
    expect(res.funcionario).toEqual({ id: 'f1', ativo: false });
  });

  it('buscarContagemChamados lê a contagem em data.contagem (não data.data)', async () => {
    (global.fetch as any).mockResolvedValue({
      ok: true,
      json: async () => ({ success: true, contagem: { f1: { em_andamento: 2, finalizados: 5 } } }),
    });

    const res = await organizacoesService.buscarContagemChamados('org-1', false, 'tok');

    expect(res.success).toBe(true);
    expect(res.contagem).toEqual({ f1: { em_andamento: 2, finalizados: 5 } });
  });

  it('buscarContagemChamados devolve erro sem quebrar quando a resposta não é JSON (endpoint ainda não implantado)', async () => {
    (global.fetch as any).mockResolvedValue({
      ok: false,
      json: async () => {
        throw new SyntaxError('Unexpected token <');
      },
    });

    const res = await organizacoesService.buscarContagemChamados('org-1', false, 'tok');

    expect(res.success).toBe(false);
  });
});
