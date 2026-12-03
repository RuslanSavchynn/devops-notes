# Нотатки: рішення і складнощі (для звіту)

## Версії

- **azurerm `~> 5.15`.** Перевірено в Terraform Registry 2026-12-03: остання версія 5.15.0 (вийшла 2026-11-24). `~> 5.15` дозволяє оновлення в межах major 5, але не перейде на 6.x з breaking changes. Точна версія зафіксована в `.terraform.lock.hcl` (його варто комітити).
- **random `~> 3.6`**: для унікального суфікса імені storage account.
- Локальний Terraform 1.15.2 (є новіший 1.17.3, але для цього коду не критично).

## Рішення

- **Ім'я storage account** глобально унікальне в усьому Azure, 3–24 символи, тільки малі літери й цифри. Тому `st<project_name><6 випадкових символів>` через `random_string`, а `project_name` обмежений regex до 3–12 символів.
- **`storage_account_id` замість `storage_account_name`** в `azurerm_storage_container`: старий аргумент deprecated ще з 4.x.
- **Lifecycle policy** фільтрує за `prefix_match = ["pg-backups/"]`, щоб правило 7 днів чіпало тільки бекапи, а не весь storage account. Azure запускає lifecycle-правила приблизно раз на добу, тому блоб може прожити трохи більше 7 днів.
- **NSG прив'язана до subnet**, а не до NIC: одне місце для правил. Прив'язувати до обох не треба: тоді трафік проходить дві NSG і їх легко розсинхронізувати.
- **Public IP Standard SKU, Static.** Basic SKU для public IP Azure виводить з експлуатації, а Standard за замовчуванням закритий, поки NSG явно не дозволить трафік.
- **`lifecycle { ignore_changes = [custom_data] }`** на VM: cloud-init виконується тільки при першому завантаженні, а зміна `custom_data` змусила б Terraform перестворити VM (разом з даними Postgres на диску).
- **Swap 2 GiB у cloud-init**: `Standard_B1s` має 1 GiB RAM, Postgres + FastAPI + nginx + Docker можуть вилетіти по OOM, особливо під час `docker pull`.
- **`postgresql-client`** на хості: на випадок, якщо скрипт бекапу запускатиме `pg_dump` поза контейнером. Якщо дамп робиться через `docker exec`, пакет не потрібен.
- **Docker з офіційного apt-репозиторію Docker** (не пакет `docker.io` з Ubuntu), бо в Ubuntu-пакеті немає `docker compose` v2 plugin або він старий. Кроки взяті з <https://docs.docker.com/engine/install/ubuntu/> (deb822-формат `docker.sources`).
- **azure-cli** ставиться через офіційний скрипт `https://aka.ms/InstallAzureCLIDeb`. Це `curl | bash`, що не ідеально з погляду безпеки, але це метод з документації Microsoft.
- **Ключ storage account в outputs** як `sensitive`. Він також лежить у `terraform.tfstate` відкритим текстом, тому state не можна комітити (є в `.gitignore`). Кращий варіант на майбутнє: SAS-токен з обмеженим строком або managed identity для VM.

## Складнощі / відкриті питання

- **SSH з GitHub Actions.** NSG пускає 22 тільки з `admin_ip_cidr`, а GitHub-hosted runners мають динамічні IP із великого пулу. Варіанти:
  1. поставити `admin_ip_cidr = "0.0.0.0/0"`: найпростіше; паролі вимкнені, вхід тільки по ключу, але порт 22 відкритий для сканерів (можна додати fail2ban);
  2. у workflow перед deploy додавати тимчасове NSG-правило з IP runner'а через `az network nsg rule create`, а після deploy видаляти (потрібен service principal у GitHub secrets);
  3. self-hosted runner на самій VM (тоді SSH з CI взагалі не потрібен).
- **Образ Ubuntu 24.04**: `Canonical / ubuntu-24_04-lts / server`. `terraform validate` не перевіряє, чи образ існує в регіоні; це видно тільки на `plan`/`apply`. Перевірити заздалегідь: `az vm image list --publisher Canonical --offer ubuntu-24_04-lts --sku server --all -o table`.
- **Azure for Students policy** може забороняти регіони або розміри VM (див. README). `validate` цього теж не ловить.
- **`az` CLI локально не встановлений** на момент написання, тому `terraform plan` не запускався (потрібна автентифікація). Перевірено тільки `init`, `fmt`, `validate` і рендер `cloud-init.yaml` через `templatefile()`.
