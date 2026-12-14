FROM centos:7.6.1810

COPY CentOS-Base.repo /etc/yum.repos.d/CentOS-Base.repo
ENV LANG en_US.utf8

RUN set -eux; \
    yum install -y bzip2 bzip2-devel curl libaio libaio-devel flex bison ncurses-devel glibc-devel patch redhat-lsb-core readline-devel \
    yum install -y unzip dos2unix vim git lrzsz net-tools libtool libtool-ltdl openssl-devel lsb_release \
    which git libtool-ltdl-devel autoconf libtool python3 python3-devel openssl-devel gcc-c++ dos2unix && \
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
