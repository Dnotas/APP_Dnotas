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

  it('mostra a foto (tag <img>), nao um chip de arquivo, quando tipo_conteudo e imagem', () => {
    const wrapper = mount(ChatBubble, { props: { mensagem: { id: 'm5', conteudo: '📷 Foto', remetente_tipo: 'cliente', tipo_conteudo: 'imagem', arquivo_url: '/uploads/chat/foto.jpg' }, mensagemRespondida: null } });
    expect(wrapper.find('img').exists()).toBe(true);
    expect(wrapper.text()).not.toContain('📎');
    expect(wrapper.text()).not.toContain('📷 Foto');
  });

  it('mostra a foto mesmo com tipo_conteudo antigo "arquivo", pela extensao (mensagem salva antes da correcao)', () => {
    const wrapper = mount(ChatBubble, { props: { mensagem: { id: 'm6', conteudo: 'foto.png', remetente_tipo: 'cliente', tipo_conteudo: 'arquivo', arquivo_url: '/uploads/chat/foto456.png', arquivo_nome: 'foto456.png' }, mensagemRespondida: null } });
    expect(wrapper.find('img').exists()).toBe(true);
    expect(wrapper.text()).not.toContain('📎');
  });

  it('anexo que nao e imagem nem audio continua mostrando o chip de arquivo', () => {
    const wrapper = mount(ChatBubble, { props: { mensagem: { id: 'm7', conteudo: 'relatorio.pdf', remetente_tipo: 'cliente', tipo_conteudo: 'arquivo', arquivo_url: '/uploads/chat/relatorio.pdf', arquivo_nome: 'relatorio.pdf' }, mensagemRespondida: null } });
    expect(wrapper.find('img').exists()).toBe(false);
    expect(wrapper.text()).toContain('relatorio.pdf');
  });

  it('mostra nome do remetente so para mensagem de sistema', () => {
    const wrapper = mount(ChatBubble, { props: { mensagem: { id: 'm4', conteudo: 'Conversa iniciada', remetente_tipo: 'sistema', remetente_nome: 'Sistema DNOTAS' }, mensagemRespondida: null } });
    expect(wrapper.text()).toContain('Sistema DNOTAS');
  });
});
