FROM nginx:alpine
# Welcome page lives outside the volume-mount target. When dist/ has an
# index.html the agent generated, that wins; otherwise nginx falls back
# to the welcome page via try_files (see assets/nginx.conf).
COPY assets/nginx.conf /etc/nginx/conf.d/default.conf
COPY assets/welcome.html /usr/share/nginx/welcome/welcome.html
COPY dist/ /usr/share/nginx/html/
EXPOSE 80
