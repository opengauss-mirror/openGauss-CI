#!/bin/bash

#yum install -y bzip2 bzip2-devel curl libaio libaio-devel flex bison ncurses-devel glibc-devel patch dkms readline-devel git  \
#which git libtool-ltdl-devel autoconf libtool python3 python3-devel python openssl-devel gcc-c++ make hostname iproute dos2unix openblas openblas-devel wget --nogpgcheck

#yum install libzstd xerces-c xerces-c-devel lz4 kernel-devel -y --nogpgcheck

#yum install jemalloc-devel libcgroup-devel libcurl-devel libedit-devel libxml2-devel lz4-devel numactl-devel unixODBC-devel zstd zstd-devel java-1.8.0-openjdk-devel openssl-devel openblas lapack openblas-devel -y --nogpgcheck

unlink /usr/lib64/libreadline.so
ln -s /usr/lib64/libreadline.so.7 /usr/lib64/libreadline.so

# build type
export WORKSPACE=/usr1/build/workspace
#export PKG_TYPE=release   ##release/debug/memcheck
export PKG_PRE_FIX=openGauss
export PKG_VERSION=8.0.0-RC1
export TARGET_OS=openEuler
export OUT_PUT_PATH=/usr1/build/workspace/result/
export VOLUME_PATH=/usr1/build/workspace/volume

#docker run传递参数
repo_branch=$1

export gcc_version=gcc14.3
if [ $repo_branch = "5.0.0" ]; then
    export PKG_VERSION=5.0.1
    export gcc_version=gcc7.3
fi

# source and branch
server_repo=https://gitcode.com/opengauss/openGauss-server.git
#server_repo=https://gitcode.com/hwworkholic/openGauss-server.git
server_branch=master
om_repo=https://gitcode.com/opengauss/openGauss-OM.git
om_branch=master
# om_repo=https://gitcode.com/zhang_xubo/openGauss-OM.git
# om_branch=master_310
jdbc_repo=https://gitcode.com/opengauss/openGauss-connector-jdbc.git
jdbc_branch=master
odbc_repo=https://gitcode.com/opengauss/openGauss-connector-odbc.git
odbc_branch=master
python_repo=https://gitcode.com/opengauss/openGauss-connector-python-psycopg2.git
python_branch=master
cm_repo=https://gitcode.com/opengauss/CM.git
cm_branch=master
dcf_repo=https://gitcode.com/opengauss/DCF.git
dcf_branch=master
cbb_repo=https://gitcode.com/opengauss/CBB.git
cbb_branch=master
dcc_repo=https://gitcode.com/opengauss/DCC.git
dcc_branch=master
plugin_repo=https://gitcode.com/opengauss/Plugin.git
plugin_branch=master

dss_repo=https://gitcode.com/opengauss/DSS.git
dss_branch=master
dms_repo=https://gitcode.com/opengauss/DMS.git
dms_branch=master

cm_restapi_repo=https://gitcode.com/opengauss/CM-RestAPI.git
cm_restapi_branch=master

hcom4db_repo=https://gitcode.com/opengauss/hcom4db.git
hcom4db_branch=master

opengauss_source=${WORKSPACE}/openGauss

obs_upload_path=obs://opengauss-test/archive_test/opengauss_dailybuild/master

build_tools=/mnt/3rd
function copy_tools() {
    cp ${build_tools}/buildtools/apache-maven-3.6.3-bin.tar.gz /usr1/build/workspace/dependency/
    cp ${build_tools}/buildtools/OpenJDK8U-jdk*.tar.gz /usr1/build/workspace/dependency/
    cp ${build_tools}/buildtools/bisheng-jdk*.tar.gz /usr1/build/workspace/dependency/
    cp ${build_tools}/buildtools/cmake-3.19.5-Linux-x86_64.tar.gz /usr1/build/workspace/dependency/cmake-3.19.5-Linux.tar.gz
    cp ${build_tools}/buildtools/scws-1.2.3.tar.bz2 /
    cp ${build_tools}/master/openGauss-third_party_binarylibs_openEuler_x86_64.tar.gz /usr1/build/workspace/openGauss-third_party_binarylibs.tar.gz
}

function download_from_gitcode() {
    repo=$1
    branch=$2
    target_dir=$3
    echo "download source [${repo}], branch [${branch}]"

    git config --global core.compression 0
    a=0
    flag=0
    while [ $a -lt 3 ]
    do
    echo $a
    rm -rf ${WORKSPACE}/OM
    timeout 120 git clone ${repo} -b ${branch} ${target_dir} > /dev/null
    if [[ $? == 0 ]] ; then
        flag=1
        break
    fi
    a=`expr $a + 1`
    done

    if [[ $flag == 0 ]] ; then
        echo "clone code failed!"
        exit 1
    fi
}

function download_source() {
    cd ${opengauss_source}
#    download_from_gitcode ${server_repo} gc_m_0722 server
    download_from_gitcode ${server_repo} ${repo_branch} server
    cd server
    cd ${opengauss_source}
    #download_from_gitcode https://gitcode.com/hu-chuntao38/openGauss-server.git docker_final server
    download_from_gitcode ${om_repo} ${repo_branch} OM
    download_from_gitcode ${jdbc_repo} ${repo_branch} jdbc
    download_from_gitcode ${odbc_repo} ${repo_branch} odbc
    download_from_gitcode ${python_repo} ${repo_branch} python_driver2
    download_from_gitcode ${cm_repo} ${repo_branch} CM
    download_from_gitcode ${dcf_repo} ${repo_branch} DCF
    download_from_gitcode ${cbb_repo} ${repo_branch} CBB
    download_from_gitcode ${dcc_repo} ${repo_branch} DCC
    download_from_gitcode ${server_repo} ${repo_branch} server_lite
    cd server_lite
 #   git reset 98d3eff --hard
    cd ${opengauss_source}
    download_from_gitcode ${plugin_repo} ${repo_branch} plugins
    cd plugins
#    git reset 676001064f8565afb3c1542e4561e21256c9747c --hard
    # 回退 openGauss-server 到 Plugin 仓 contrib/dolphin/sync-plugin.md 中记录的 commitid
    # server_commit=$(tr -d '[:space:]' < ${opengauss_source}/plugins/contrib/dolphin/sync-plugin.md)
    # cd ${opengauss_source}/server
    # git checkout ${server_commit}
    # echo "server_commit: ${server_commit}"

    cd ${opengauss_source}
    download_from_gitcode ${cm_restapi_repo} ${repo_branch} cm_restapi
    cd cm_restapi
    cd ${opengauss_source}
    download_from_gitcode ${dss_repo} ${repo_branch} DSS
    download_from_gitcode ${dms_repo} ${repo_branch} DMS
    download_from_gitcode ${hcom4db_repo} ${repo_branch} hcom4db
}

function prepare_plugins() {
    echo "prepare plugins"
    cp -r ${opengauss_source}/plugins/contrib/dolphin ${opengauss_source}/server/contrib/
    #cp -r ${opengauss_source}/plugins/contrib/whale ${opengauss_source}/server/contrib/
    cp -r ${opengauss_source}/plugins/contrib/assessment ${opengauss_source}/server/contrib/
    cp -r ${opengauss_source}/plugins/contrib/spq_plugin ${opengauss_source}/server/contrib/
    cp -r ${opengauss_source}/plugins/contrib/age ${opengauss_source}/server/contrib/
    cp -r ${opengauss_source}/plugins/contrib/chparser ${opengauss_source}/server/contrib/
    cp -r ${opengauss_source}/plugins/contrib/chparser ${opengauss_source}/server_lite/contrib/
    #cp -r ${opengauss_source}/plugins/contrib/datavec ${opengauss_source}/server/contrib/
    cd ${opengauss_source}/server/contrib/dolphin
    make write_git_commit git_repo_path=${opengauss_source}/plugins -k
    mv ${opengauss_source}/plugins/contrib/dolphin ${opengauss_source}/server_lite/contrib/
    mv ${opengauss_source}/plugins/contrib/chparser ${opengauss_source}/server_lite/contrib/
    cp -r ${opengauss_source}/plugins/contrib/age ${opengauss_source}/server_lite/contrib/
    cd ${opengauss_source}/server_lite/contrib/dolphin
    make write_git_commit git_repo_path=${opengauss_source}/plugins -k
    chmod 755 -R  ${opengauss_source}/server/contrib
}

function prepare_tools() {

    # prepare 3rd
    cd ${WORKSPACE};
    
    mkdir openGauss-third_party_binarylibs
    tar -zxf openGauss-third_party_binarylibs.tar.gz -C openGauss-third_party_binarylibs --strip-components 1

    os_plat=""
    if [ "$(uname -p)" == "x86_64" ]; then
        os_plat=openeuler_x86_64
    else
        os_plat=openeuler_aarch64
    fi
#    rm -rf ${WORKSPACE}/openGauss-third_party_binarylibs/kernel/component/*
    # import gcc env
    export os_platform=${os_plat}
    export GCC_PATH=${WORKSPACE}/openGauss-third_party_binarylibs/buildtools/$gcc_version/
    export CC=$GCC_PATH/gcc/bin/gcc
    export CXX=$GCC_PATH/gcc/bin/g++
    export LD_LIBRARY_PATH=$GCC_PATH/gcc/lib64:$GCC_PATH/isl/lib:$GCC_PATH/mpc/lib/:$GCC_PATH/mpfr/lib/:$GCC_PATH/gmp/lib/:$LD_LIBRARY_PATH
    export PATH=$GCC_PATH/gcc/bin:$PATH

    # we need cmake version >= 3.16
    # cmake
    cd ${WORKSPACE}/dependency
    mkdir cmake
    tar -xf cmake-3.19.5-Linux.tar.gz -C cmake --strip-components 1
    export CMAKEHOME=${WORKSPACE}/dependency/cmake
    export LD_LIBRARY_PATH=$CMAKEHOME/lib:$LD_LIBRARY_PATH
    export PATH=${CMAKEHOME}/bin:${PATH}
    # echo "compile cmake..."
    # cd ${WORKSPACE}/dependency
    # mkdir cmake
    # tar -xf cmake-3.18.6.tar.gz -C cmake --strip-components 1
    # cd cmake
    # ./configure --prefix=/usr/local/
    # make -sj && make install -sj
    # if [ $? -ne 0 ];then
    #     echo "compile cmake failed ..."
    #     exit 1
    # fi
    # echo "compile cmake success..."
    
    # build scws
    cd /
    tar -jxf scws-1.2.3.tar.bz2
    mkdir /scws
    cd scws-1.2.3
    ./configure --prefix=/scws
    make -sj install
    tar -czvf /scws.tar.gz /scws
    export PATH=/scws/bin/:$PATH
    export LD_LIBRARY_PATH=/scws/lib/:$LD_LIBRARY_PATH    
}

function load_obs() {
    echo "build opengauss finished......"
    echo "show build files......"
    ls -l ${VOLUME_PATH}
    
    (
        cd ${VOLUME_PATH}
        package_list=$(ls *.tar.gz | grep "openGauss" | xargs -n 1 basename)
        for package_name in ${package_list[@]};
        do
            sha256sum -b $package_name > $package_name.sha256
        done
    )

    mkdir /obs
    cd /obs
    cp ${build_tools}/obstools/obsutil_linux_amd64.tar.gz .
    tar -zxvf obsutil_linux_amd64.tar.gz -C . --strip-components=1
    ls -l 
    chmod 777 obsutil
    ./obsutil config -i=${OBS_ARCHIVETEST_AK} -k=${OBS_ARCHIVETEST_SK} -e=obs.ap-southeast-1.myhuaweicloud.com
    ./obsutil mkdir ${obs_upload_path}/openEuler20.03 -e obs.ap-southeast-1.myhuaweicloud.com
    ./obsutil mkdir ${obs_upload_path}/openEuler20.03/x86 -e obs.ap-southeast-1.myhuaweicloud.com
    obs_util_bin=$(pwd)/obsutil
    cd ${VOLUME_PATH}
    for file in *; do
        ${obs_util_bin} cp -f ${file} ${obs_upload_path}/openEuler20.03/x86/ -e obs.ap-southeast-1.myhuaweicloud.com
    done
}

echo "build opengauss entry"

start_time=$(date +'%F %H:%M:%S')

copy_tools

download_source

#prepare_plugins

prepare_tools

echo "start to build opengass and package..."
echo "sh -x package_ci_master.sh -d ${WORKSPACE} -t ${PKG_TYPE} -v ${PKG_VERSION} -b build -o ${OUT_PUT_PATH} -l ${WORKSPACE}/openGauss-third_party_binarylibs" > /home/aaa
echo "sh -x package_ci_master.sh -d ${WORKSPACE} -t ${PKG_TYPE} -v ${PKG_VERSION} -b build -o ${OUT_PUT_PATH} -l ${WORKSPACE}/openGauss-third_party_binarylibs"
sh package_ci_master.sh -d ${WORKSPACE} -t ${PKG_TYPE} -v ${PKG_VERSION} -b build -o ${OUT_PUT_PATH} -l ${WORKSPACE}/openGauss-third_party_binarylibs


if [ $? -ne 0 ]; then
    sleep 600
    exit 1
fi

#debug
echo "/usr1/build/workspace/openGauss/server/build/script/makemppdb_pkg.log"
cat /usr1/build/workspace/openGauss/server/build/script/makemppdb_pkg.log
echo "ls -l /usr1/build/workspace/openGauss/server/mppdb_temp_install/lib | grep libpq_ce"
ls -l /usr1/build/workspace/openGauss/server/mppdb_temp_install/lib | grep libpq_ce

set -e

echo "----make user and install-----"

useradd omm1
cp -r /usr1/build/workspace/openGauss/server/mppdb_temp_install /home/omm1
chown -R omm1:omm1 /home/omm1/mppdb_temp_install

echo "
export GAUSSHOME=/usr1/build/workspace/openGauss/server/mppdb_temp_install
export LD_LIBRARY_PATH=\$GAUSSHOME/lib:\$LD_LIBRARY_PATH
export PATH=\$GAUSSHOME/bin:\$PATH
" > /home/omm1/.bashrc

su - omm1 -c "
export GAUSSHOME=/usr1/build/workspace/openGauss/server/mppdb_temp_install
export LD_LIBRARY_PATH=\$GAUSSHOME/lib:\$LD_LIBRARY_PATH
export PATH=\$GAUSSHOME/bin:\$PATH
gs_initdb -D /home/omm1/data -E UTF-8 --nodename=node1 -U omm1 -w Huawei@123
gs_ctl start -D /home/omm1/data
gsql -d postgres -c \"select 1;\"
"

if [ $? -ne 0 ]; then
    echo "错误：gsql命令执行失败！"
    exit 1
fi

mv ${OUT_PUT_PATH}/* ${VOLUME_PATH}/

sh build_lite.sh
if [ $? -ne 0 ]; then
    exit 1
fi
mv ${opengauss_source}/server_lite/output/* ${VOLUME_PATH}/

load_obs

# OUT_PUT_PATH:/usr1/gauss_jenkins/jenkins/workspace/output/compile/release,TARGET_PKG_NAME:openGauss_3.0.1_PACKAGES_RELEASE.tar.gz
# PKG_TYPE release/debug/memcheck
# PKG_VERSION  3.0.1
# TARGET_OS  CentOS7.6
# branch 3.0.0
end_time=$(date +'%F %H:%M:%S')

echo "build opengauss end..."

# i=0
# while ((i < 50000))
# do 
# echo "build opengauss...";
# sleep 20000;
# ((i++))
# done

echo "build opengauss start time $start_time ."
echo "build opengauss end time $end_time ."
