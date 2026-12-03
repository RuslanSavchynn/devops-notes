# Terraform: інфраструктура в Azure

Що створюється:

- resource group `rg-<project_name>`
- VNet `10.10.0.0/16` + subnet `10.10.1.0/24`
- NSG: 22 тільки з `admin_ip_cidr`, 80 і 443 з будь-якої адреси
- статичний public IP (Standard SKU)
- Ubuntu 24.04 LTS VM (`vm_size`, за замовчуванням `Standard_B1s`), вхід тільки по SSH-ключу
- cloud-init: Docker Engine + compose plugin, azure-cli, `postgresql-client`, swap 2 GiB, каталог `/opt/app`
- Storage Account (Standard LRS, приватний) + контейнер `pg-backups`, lifecycle-правило видаляє блоби, старші за 7 днів

## Що треба мати

- Terraform >= 1.9
- Azure CLI (`az`): <https://learn.microsoft.com/cli/azure/install-azure-cli>. На macOS: `brew install azure-cli`
- SSH-ключ (якщо нема: `ssh-keygen -t ed25519`)

## Кроки

1. Увійти в Azure і вибрати підписку:

   ```bash
   az login
   az account show --query "{name:name, id:id}" -o table
   ```

2. Створити свій файл змінних:

   ```bash
   cd infra/terraform
   cp terraform.tfvars.example terraform.tfvars
   ```

   Заповнити `subscription_id` (з `az account show --query id -o tsv`), `admin_ip_cidr` (свій IP: `curl -s https://ifconfig.me`, дописати `/32`) і за потреби `location`, `vm_size`, `ssh_public_key_path`. `terraform.tfvars` у `.gitignore`, у git він не потрапить.

3. Ініціалізація, план, створення:

   ```bash
   terraform init
   terraform plan -out tfplan
   terraform apply tfplan
   ```

   `apply` створює платні ресурси (VM, диск, IP, storage), гроші списуються з кредиту Azure for Students.

4. Отримати outputs:

   ```bash
   terraform output
   terraform output -raw public_ip
   terraform output -raw ssh_command
   terraform output -raw storage_account_name
   terraform output -raw storage_account_key   # sensitive, тому окремою командою
   ```

5. Зайти на VM і перевірити, що cloud-init відпрацював (займає кілька хвилин після створення):

   ```bash
   ssh azureuser@$(terraform output -raw public_ip)
   cloud-init status --wait
   docker version && docker compose version && az version
   ```

6. Знищити все, коли більше не треба (щоб не витрачати кредит):

   ```bash
   terraform destroy
   ```

## Azure for Students: обмеження регіонів і розмірів VM

На підписках Azure for Students часто стоїть Azure Policy, яка дозволяє лише кілька регіонів, а деякі розміри VM можуть бути недоступні в конкретному регіоні. Якщо `apply` падає з `RequestDisallowedByPolicy` або `SkuNotAvailable`, перевір:

```bash
# Які policy призначені на підписку (шукай щось на кшталт "Allowed locations")
az policy assignment list --query "[].{name:name, displayName:displayName}" -o table

# Параметри конкретного assignment (там буде список дозволених регіонів)
az policy assignment show --name <name> --query parameters
```

```bash
# Чи доступний розмір VM у регіоні (колонка Restrictions має бути None)
az vm list-skus --location westeurope --size Standard_B --all --output table
```

Після цього поміняй `location` / `vm_size` у `terraform.tfvars` і повтори `terraform plan`.

## SSH з GitHub Actions

NSG пускає порт 22 тільки з `admin_ip_cidr`. GitHub-hosted runners мають змінні IP, тому deploy по SSH з CI з такою NSG не пройде. Варіанти описані в [NOTES.md](NOTES.md).
