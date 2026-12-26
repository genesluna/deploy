# deploy

Action que publica um projeto num servidor Nomad, por túnel SSH. Não guarda segredo nenhum.

A chave SSH só alcança a API do Nomad. Quem autoriza é a identidade que o GitHub assina para cada workflow
(OIDC): o servidor confere repositório, branch e evento, e devolve um acesso de 20 minutos que só mexe naquele
projeto.

```yaml
deploy:
  runs-on: ubuntu-24.04-arm
  permissions:
    contents: read
    packages: write
    id-token: write
  steps:
    - uses: actions/checkout@v7
    # ... construir e enviar a imagem ao ghcr.io ...
    - uses: genesluna/deploy@SHA
      with:
        chave_ssh: ${{ secrets.DEPLOY_CHAVE_SSH }}
        servidor: ${{ secrets.DEPLOY_SERVIDOR }}
        imagem: ghcr.io/dono/projeto:${{ github.sha }}
```

O job fica em `deploy/nomad.hcl` (ou no caminho da entrada `job`) e recebe as variáveis `imagem`,
`registro_usuario` e `registro_senha`. As duas últimas valem só enquanto o workflow roda.
Exemplo completo: [ladrilho](https://github.com/genesluna/ladrilho/blob/main/deploy/nomad.hcl).
