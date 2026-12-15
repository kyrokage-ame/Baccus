#!/bin/sh
export JAVA_TOOL_OPTIONS="-Dfile.encoding=utf-8 -Djava.net.preferIPv4Stack=true -Djavax.net.ssl.trustStore=$HOME/workspace/tools/baccus-cacerts -Djavax.net.ssl.trustStorePassword=changeit"
export GRADLE_OPTS="-Xmx1g -Dfile.encoding=utf-8 -Djava.net.preferIPv4Stack=true -Djavax.net.ssl.trustStore=$HOME/workspace/tools/baccus-cacerts -Djavax.net.ssl.trustStorePassword=changeit"
exec "$HOME/workspace/tools/gradle-9.9.1/bin/gradle" "$@"
