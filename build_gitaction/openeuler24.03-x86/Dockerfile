FROM openeuler-24.03-lts:latest

RUN echo "nameserver 114.114.114.114" > /etc/resolv.conf && \
    echo "nameserver 8.8.8.8" >> /etc/resolv.conf

COPY openEuler.repo /etc/yum.repos.d/
ENV LANG en_US.utf8

RUN set -eux; \
    yum install -y bzip2 bzip2-devel curl libaio libaio-devel flex bison ncurses-devel glibc-devel patch dkms readline-devel \
    which git libtool-ltdl-devel autoconf libtool python3 python3-devel python openssl-devel gcc-c++ make hostname iproute dos2unix wget \
    libzstd xerces-c xerces-c-devel krb5-devel.x86_64 krb5.x86_64 openeuler-lsb.x86_64 zlib.x86_64 zlib-devel.x86_64 \
    jemalloc-devel libcgroup-devel libcurl-devel libedit-devel libxml2-devel lz4-devel numactl-devel unixODBC-devel \
    zstd zstd-devel java-1.8.0-openjdk-devel openssl-devel openblas lapack openblas-devel openblas openblas-devel && \
    mkdir -p /usr1/build/workspace/ && \
    mkdir /usr1/build/workspace/volume && mkdir /usr1/build/workspace/openGauss && mkdir /usr1/build/workspace/result && \
    mkdir /usr1/build/workspace/dependency && \
    touch /usr1/build/workspace/build.log
    

COPY entrypoint.sh /usr/local/bin/
COPY package_ci_master.sh /usr/local/bin/
COPY build_lite.sh /usr/local/bin/
RUN chmod 755 /usr/local/bin/entrypoint.sh;ln -s /usr/local/bin/entrypoint.sh /
RUN chmod 755 /usr/local/bin/package_ci_master.sh;ln -s /usr/local/bin/package_ci_master.sh /
RUN chmod 755 /usr/local/bin/build_lite.sh;ln -s /usr/local/bin/build_lite.sh / 

ENTRYPOINT ["entrypoint.sh"]

CMD ["tail -f /usr1/build/workspace/build.log"]
