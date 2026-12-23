# Версия подставляется на этапе сборки; в итоговом образе nginx работает не под root.
FROM nginxinc/nginx-unprivileged:1.30.6-alpine-slim AS site
ARG APP_VERSION=dev
USER root
COPY html/ /site/
COPY nginx/default.conf /conf/default.conf
# chmod: права файлов не должны зависеть от umask того, кто клонировал репозиторий.
RUN sed -i "s|__APP_VERSION__|${APP_VERSION}|g" /site/index.html \
 && printf '%s\n' "${APP_VERSION}" > /site/version \
 && chmod -R a+rX /site /conf

FROM nginxinc/nginx-unprivileged:1.30.6-alpine-slim
COPY --from=site /conf/default.conf /etc/nginx/conf.d/default.conf
COPY --from=site /site/ /usr/share/nginx/html/
USER 101
EXPOSE 8080
