# Тестовое приложение диплома

nginx со статической страницей, на которой видна версия образа. Часть дипломного проекта, общее описание и
инфраструктура: [devops-diplom-infra](https://github.com/vpakspace/devops-diplom-infra).

> **Стенд удалён 29.12.2026, после зачёта.** Приложение по адресу ниже больше не работает, а образ из реестра
> не скачивается. Workflow `ci` отключён: реестра, в который он отправлял образы, больше нет. Как развернуть
> всё заново, описано в [README инфраструктуры](https://github.com/vpakspace/devops-diplom-infra#развернуть-с-нуля);
> перед релизом приложения нужно включить CI: `gh workflow enable ci`.

- Приложение: `http://89.169.133.214/`
- Образ: `cr.yandex/crpnfbpfueh722h37u8m/diplom-app:v1.0.2`, скачивался без авторизации

![Приложение](img/app.png)

## Состав

```text
html/              страница
nginx/             конфигурация: порт 8080, /healthz, /version
Dockerfile         образ
deploy/            Deployment, Service, Ingress (kustomize)
tests/smoke.sh     проверка работающего приложения
.github/workflows/ CI/CD
```

## Образ

[Dockerfile](Dockerfile) собирается в два этапа на `nginxinc/nginx-unprivileged:1.30.6-alpine-slim`: первый
подставляет версию в страницу, второй берёт только готовые файлы. nginx работает под uid 101, версия nginx
в заголовках не раскрывается. В кластере у контейнера файловая система только для чтения, без capabilities;
namespace требует профиль Pod Security `restricted`.

```bash
docker build --build-arg APP_VERSION=dev -t diplom-app:dev .
docker run -d --read-only --tmpfs /tmp -p 8080:8080 diplom-app:dev
tests/smoke.sh http://127.0.0.1:8080 dev
```

## CI/CD

[ci.yml](.github/workflows/ci.yml):

| Событие | Что происходит | Метка образа |
|---|---|---|
| коммит в любую ветку | сборка, проверка контейнера, отправка в реестр | `sha-<7 символов>` |
| тег `vX.Y.Z` | то же, затем деплой в кластер и проверка по публичному адресу | `vX.Y.Z` |

Релиз:

```bash
git tag -a v1.0.3 -m "что изменилось"
git push origin v1.0.3
```

Запуски:

![Запуски CI](img/01_actions_ci.png)

Релиз `v1.0.2`: сборка образа и деплой с проверкой по публичному адресу.

![Релиз](img/02_run_release.png)

## Права CI

| Секрет | Что даёт |
|---|---|
| `YC_CI_KEY` | ключ аккаунта `diplom-ci`: только отправка образов в реестр диплома |
| `KUBE_CONFIG` | ServiceAccount `app/deployer`: создание и изменение Deployment, Service и Ingress в namespace `app`; удалять и читать Secret нельзя |

Токен в `KUBE_CONFIG` действует 90 дней. Обновление: `scripts/ci-kubeconfig.sh` в репозитории
[devops-diplom-k8s](https://github.com/vpakspace/devops-diplom-k8s), затем `scripts/ci-secrets.sh` в
репозитории инфраструктуры. Сторонние actions закреплены по SHA.
