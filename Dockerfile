# The image for building
FROM alpine:edge as base
ENV LANG=en_US.UTF-8

# Install runtime dependencies
RUN apk add boost openssl websocket++ curl editline bash

FROM base as build 

# Install buildtime dependencies
RUN apk add clang autoconf automake libtool make cmake ninja git boost-dev openssl-dev curl-dev editline-dev

# Add source code
ADD . /acloudbank-core
RUN mkdir /acloudbank-core/build
WORKDIR /acloudbank-core/build

# Configure
RUN  cmake -GNinja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/opt/acloudbank -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ -DBoost_USE_STATIC_LIBS=OFF ..
# We need this CXXFLAG to bypass a telltale template syntax error with the container's compiler. Remove it when it's no longer needed.
RUN cmake -DCMAKE_CXX_FLAGS_RELEASE='-Wno-missing-template-arg-list-after-template-kw' ..
RUN ninja programs/witness_node/install programs/cli_wallet/install programs/genesis_util/install
# Obtain version
RUN mkdir -p /opt/acloudbank/etc && \
    git rev-parse --short HEAD > /opt/acloudbank/etc/version

# The final image
FROM base
LABEL maintainer="The acloudbank SOSCE"

RUN apk add setpriv
COPY --from=build /opt/acloudbank /opt/acloudbank

WORKDIR /
RUN addgroup -g 10001 acloudbank
RUN adduser -D -u 10000 -G acloudbank -s /bin/bash -h /var/lib/acloudbank acloudbank
ENV HOME /var/lib/acloudbank
RUN echo 'export PATH=$PATH:/opt/acloudbank/bin' >> /etc/bash/acb-path.sh
RUN chown acloudbank:acloudbank -R /var/lib/acloudbank

# Default exec/config files
ADD docker/default_config.ini /opt/acloudbank/etc/config.ini
ADD docker/default_logging.ini /opt/acloudbank/etc/logging.ini
ADD docker/entrypoint.sh /opt/acloudbank/bin/entrypoint.sh
RUN chmod a+x /opt/acloudbank/bin/entrypoint.sh

# Volume
VOLUME ["/var/lib/acloudbank", "/opt/acloudbank/etc"]

# rpc service:
EXPOSE 8090
# p2p service:
EXPOSE 1776

# Make Docker send SIGINT instead of SIGTERM to the daemon
STOPSIGNAL SIGINT

# Temporarily commented out due to permission issues caused by older versions, to be restored in a future version
#USER acloudbank:acloudbank

# default execute entry
ENTRYPOINT ["/opt/acloudbank/bin/entrypoint.sh"]
