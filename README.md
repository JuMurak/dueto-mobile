# Dueto Mobile

O Dueto Mobile é um aplicativo desenvolvido como parte do meu Trabalho de Conclusão de Curso em Análise e Desenvolvimento de Sistemas no IFSP Campus Campinas.

O projeto foi criado como uma versão mobile do sistema Dueto Web, com o objetivo de facilitar o gerenciamento compartilhado de finanças, tarefas e compromissos entre casais, de forma prática e acessível no dia a dia.

## Objetivo do projeto

A proposta do aplicativo é permitir que duas pessoas vinculadas no sistema possam organizar informações em comum dentro de um mesmo ambiente, com foco em:

- controle de gastos compartilhados;
- definição de limites por categoria;
- organização de tarefas;
- registro de eventos e compromissos;
- gerenciamento do vínculo entre os usuários.

## Tecnologias utilizadas

- Flutter
- Dart
- Supabase
- PostgreSQL

## Principais funcionalidades

- cadastro e login com autenticação por e-mail;
- confirmação de conta por e-mail;
- envio, aceite, rejeição e cancelamento de convite entre usuários;
- criação do vínculo de casal;
- cadastro, edição, exclusão e visualização de gastos;
- definição de limites por categoria;
- cadastro e acompanhamento de tarefas;
- cadastro e acompanhamento de eventos;
- compartilhamento de dados somente após o aceite do convite.

## Organização geral do projeto

A aplicação foi estruturada de forma modular, separando a configuração inicial, autenticação, páginas principais da interface e componentes reutilizáveis.

De forma geral, o projeto contém:

- inicialização do app e configuração do Supabase;
- controle de autenticação e liberação de acesso;
- páginas dos módulos principais;
- navegação inferior entre as áreas do sistema;
- componentes de apoio para feedback visual ao usuário.

## Segurança e acesso aos dados

Um dos pontos centrais do projeto é o controle de acesso aos dados compartilhados. O sistema foi desenvolvido para que cada usuário tenha acesso apenas às informações do vínculo ao qual pertence.

Esse controle foi feito no backend com políticas de segurança no banco de dados, garantindo que os dados só sejam compartilhados após a criação formal do vínculo entre os dois usuários.

## Sobre este trabalho

Este aplicativo foi desenvolvido com finalidade acadêmica como parte do TCC intitulado:

**Desenvolvimento do Dueto Mobile: Uma Aplicação para Gestão Compartilhada de Finanças e Organização de Rotina entre Casais**

O desenvolvimento envolveu levantamento de requisitos, modelagem do sistema, implementação incremental, integração com backend em nuvem e validação funcional das principais operações do aplicativo.

## Como executar
1. Instale o Flutter
2. Execute `flutter pub get`
3. Configure o arquivo `lib/supabase_config.dart` com os dados do seu projeto Supabase
4. Rode com `flutter run`

## Observação
O arquivo `lib/supabase_config.example.dart` serve como modelo de configuração.