# 攻击机镜像。
#
# 为什么不是 Kali：这台机器连不上 Docker Hub（registry 超时），只能拿本地已有的镜像当基础。
# symbiont-server 是 Debian 13 + python + apt，装工具够用，也能 pip 装 sqlmap。
#
# 为什么容器里用 root：真实靶场的攻击机（Kali）就是 root 身份，扫描和抓包都需要原始套接字。
# 这台机器只在 10.20.10.0/24 里，不对外。
FROM symbiont-server:local

USER root

RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      nmap \
      curl \
      iproute2 \
      dnsutils \
      netcat-openbsd \
      default-mysql-client \
      tcpdump \
      ssldump \
      jq \
      less \
      vim-tiny \
      ca-certificates \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

RUN pip install --no-cache-dir sqlmap

WORKDIR /work
CMD ["sleep", "infinity"]
