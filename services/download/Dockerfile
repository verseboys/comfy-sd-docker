FROM bash:alpine3.19

RUN apk update && apk add parallel aria2
COPY . /docker
RUN chmod +x /docker/download.sh /docker/download-krea2-models.sh
ENTRYPOINT ["/docker/download.sh"]
