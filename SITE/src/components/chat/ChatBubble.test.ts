import { describe, it, expect } from 'vitest';
import { mount } from '@vue/test-utils';
import ChatBubble from './ChatBubble.vue';

describe('ChatBubble', () => {
  it('renderiza sem o preview quando a mensagem respondida não foi encontrada', () => {
    const wrapper = mount(ChatBubble, { props: { mensagem: { id: 'm2', conteudo: 'oi', remetente_tipo: 'cliente', responde_mensagem_id: 'm1-nao-existe' }, mensagemRespondida: null } });
    expect(wrapper.text()).toContain('oi');
  });

  it('mostra o preview quando a mensagem respondida foi passada', () => {
    const wrapper = mount(ChatBubble, { props: { mensagem: { id: 'm2', conteudo: 'resposta', remetente_tipo: 'cliente', responde_mensagem_id: 'm1' }, mensagemRespondida: { id: 'm1', conteudo: 'pergunta original', remetente_tipo: 'funcionario' } } });
    expect(wrapper.text()).toContain('pergunta original');
  });

  it('mostra o AudioPlayer quando tipo_conteudo e audio e ha arquivo_url', () => {
    const wrapper = mount(ChatBubble, { props: { mensagem: { id: 'm3', conteudo: '[audio]', remetente_tipo: 'cliente', tipo_conteudo: 'audio', arquivo_url: '/uploads/chat/a.m4a' }, mensagemRespondida: null } });
    expect(wrapper.find('audio').exists()).toBe(true);
  });

  it('mostra nome do remetente so para mensagem de sistema', () => {
    const wrapper = mount(ChatBubble, { props: { mensagem: { id: 'm4', conteudo: 'Conversa iniciada', remetente_tipo: 'sistema', remetente_nome: 'Sistema DNOTAS' }, mensagemRespondida: null } });
    expect(wrapper.text()).toContain('Sistema DNOTAS');
  });
});
