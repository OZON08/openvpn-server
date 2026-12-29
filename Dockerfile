# Start from Alpine base image
FROM alpine:3.25
LABEL maintainer="OZON08 <65833863+OZON08@users.noreply.github.com>"
# Version of the release, also shown by openvpn-ui
ARG VERSION=0.7.2
LABEL version="$VERSION"

# Set the working directory to /opt/app
WORKDIR /opt/app

RUN apk --no-cache --no-progress upgrade && apk --no-cache --no-progress add bash oath-toolkit-oathtool libqrencode-tools tini curl ip6tables iptables openvpn easy-rsa

#Install Latest RasyRSA Version
RUN chmod 755 /usr/share/easy-rsa/*

# Copy all files in the current directory to the /opt/app directory in the container
COPY bin /opt/app/bin
COPY docker-entrypoint.sh /opt/app/docker-entrypoint.sh
RUN mkdir -p /opt/app/clients \
    /opt/app/db \
    /opt/app/log \
    /opt/app/pki \
    /opt/app/staticclients \
    /opt/app/config

# Add the openssl-easyrsa.cnf file to the easy-rsa directory
COPY openssl-easyrsa.cnf /opt/app/easy-rsa/

# Strip Windows line endings and make all scripts executable, also for nobody
RUN sed -i 's/\r$//' docker-entrypoint.sh bin/* && \
    chmod 755 docker-entrypoint.sh bin/* && \
    echo "$VERSION" > version

# Expose the OpenVPN port (1194/udp)
EXPOSE 1194/udp

# Set the entrypoint to the docker-entrypoint.sh script, passing in the following arguments:
# $REQ_COUNTRY $REQ_PROVINCE $REQ_CITY $REQ_ORG $REQ_OU $REQ_CN
# tini is PID 1: it passes signals on and removes finished processes that lost their parent,
# which OpenVPN does not do. With -s this also works below another init, as with "init: true".
ENTRYPOINT ["/sbin/tini", "-s", "--", "/opt/app/docker-entrypoint.sh"]