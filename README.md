# Ollama Wrapper and API Key Management Scripts

For Ollama Systemd Service, Open WebUI container, and API Key Management

Uses Ansible-Vault for lightweight and ease of use

Everything is kept pretty simple so you can modify it to fit your needs

__NOTE:__

    This repo contains the plaintext "keys.example" file
    It's only an example of how to organize your API keys
        ALWAYS ENSURE THIS FILE IS ENCRYPTED.
    If using ansible-vault, it will look like "keys.enc" when encrypted


__Requirements:__

Ollama systemd, Open WebUI container, ansible-vault

## Quickstart

1. Add your API Keys to the "keys" file
2. Use ansible-vault or a tool of your choice to encrypt the file  
(you'll have to modify api.sh if you use something other than ansible-vault)
3. Place the "api.sh", "ollama.sh", and "keys.enc" file in a directory together
4. Set file permissions on "keys.enc" (`chmod 600 keys.enc`)
5. Source the files of the directory in your ~/.bashrc file

```bash
# .bashrc
directory="YOUR_LOCATION"
for file in "$directory/*.sh"; do
    if [[ -f $file ]]; then
        source $file
    fi
done
```
6. Start using the API and Ollama commands (they come with autocomplete)

```
API command examples:

    - $ expose_api_keys
    - $ expose_api_keys <tab>

Ollama command examples:

    - $ ollama status
    - $ ollama service <tab>
```


## Using An Alternative to Ansible-Vault

You could swap Ansible-Vault with other Secret Management services like AWS SecretsManager or Vault

Though you'll have to modify the "api.sh" file

__AWS Secrets Manager__
```bash
OPENAI_API_KEY=$(aws secretsmanager get-secret-value --secret-id <YourSecretNameOrARN> [--version-id <YourVersionID>])
```

__Hashicorp Vault__
```bash
# If Vault is remote or in a container and CLI isn't on local machine:
OPENAI_API_KEY=$(curl -s -H "X-Vault-Token: $VAULT_TOKEN" "$VAULT_ADDR/v1/secret/data/$SECRET_PATH" | jq -r ".data.data.OPENAI_API_KEY")

# If Vault CLI is installed on local machine:
OPEN_API_KEY=$(vault kv get -field=OPENAI_API_KEY $SECRET_PATH)
```


## Contents:

__api.sh__

    Manage API Keys
    Includes: expose_api_keys, hide_api_keys, show_all_api_keys, etc.

    - expose_api_keys: Export one, many, or all API Keys to the current ENV

    - hide_api_keys: Unset one, many, or all API Keys from the current ENV

    - show_all_api_keys: Get status of all API Keys

__ollama.sh__

    Add some functionality to Ollama CLI.
    Includes: status, log, gpu-restart, service, and webui subcommands

    - status: Show Ollama systemd service, Nvidia GPU, and Open Webui container status

    - log: Stream current logs from systemd service

    - gpu-restart: Stop service, try to reload nvidia modules, and start again

    - service [start|stop|restart|status]: Additional commands for service management

    - webui [start|stop|restart|status]: Additional commands for Open WebUI container management


__keys__

    Contains the API Keys.
    This should always be encrypted


__keys.enc__

    The encrypted keys file using Ansible-Vault
    This is how the keys should always be


## Adding more API Keys:

When first starting, create a plaintext file and paste all your keys.  
Then encrypt the keys.

To add or update the API Keys, decrypt the keys file and modify it.  
Make sure to encrypt it again when you're finished

The encrypted keys file will be the source of truth, and the api.sh will pull from it

Note:

    I wasn't sure on the best implementation for reading from the encrypted keys file,  
    so I used Claude to troubleshoot and review (as you can probably tell from all the comments)

## Security

Ensure keys file is always encrypted

Set proper file permissions

Add keys file to .gitignore  
(the keys.enc in this repo doesn't contain any actual API Key data)
