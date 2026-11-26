const _nomes = {
  'SHOPEE': 'Shopee',
  'MERCADOLIVRE': 'Mercado Livre',
  'NUVEMSHOP': 'Nuvemshop',
  'TIKTOK': 'TikTok Shop',
  'SHEIN': 'Shein',
  'TEMU': 'Temu',
  'YAMPI': 'Yampi',
  'AMAZON': 'Amazon',
};

String nomeMarketplace(String codigo) => _nomes[codigo.toUpperCase()] ?? codigo;
