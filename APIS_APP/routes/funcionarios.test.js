jest.mock('@supabase/supabase-js');
const request = require('supertest');
const express = require('express');

function appComFuncionariosRouter(supabaseMock) {
  jest.resetModules();
  const { createClient } = require('@supabase/supabase-js');
  createClient.mockReturnValue(supabaseMock);
  const funcionariosRoutes = require('./funcionarios');
  const app = express();
  app.use(express.json());
  app.use('/api/funcionarios', funcionariosRoutes);
  return app;
}

describe('POST /api/funcionarios/:funcionario_id/toggle-status', () => {
  it('liga o próprio status de atendimento sem precisar de token admin', async () => {
    const eq2 = jest.fn().mockReturnValue({
      select: () => ({ single: async () => ({ data: { nome: 'Ana', atendimento_ativo: true }, error: null }) }),
    });
    const eq1 = jest.fn().mockReturnValue({ eq: eq2 });
    const update = jest.fn().mockReturnValue({ eq: eq1 });
    const from = jest.fn().mockReturnValue({ update });
    const app = appComFuncionariosRouter({ from });

    const res = await request(app).post('/api/funcionarios/f1/toggle-status').send({ atendimento_ativo: true });

    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(update).toHaveBeenCalledWith({ atendimento_ativo: true });
  });

  it('404 quando o funcionário não existe ou está inativo', async () => {
    const eq2 = jest.fn().mockReturnValue({
      select: () => ({ single: async () => ({ data: null, error: { message: 'not found' } }) }),
    });
    const eq1 = jest.fn().mockReturnValue({ eq: eq2 });
    const update = jest.fn().mockReturnValue({ eq: eq1 });
    const from = jest.fn().mockReturnValue({ update });
    const app = appComFuncionariosRouter({ from });

    const res = await request(app).post('/api/funcionarios/f-inexistente/toggle-status').send({ atendimento_ativo: false });

    expect(res.status).toBe(404);
  });
});
