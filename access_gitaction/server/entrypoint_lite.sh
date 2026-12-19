#!/bin/bash

export WORKSPACE=/usr1/build/workspace
export server_repo=https://gitcode.com/opengauss/openGauss-server.git
export gitcodeTargetBranch=${GITCODE_TARGET_BRANCH}
export gitcodePullRequestIid=${GITCODE_PR_IID}

echo "---------------------------- run lite ---------------------------- "
echo "gitcodeTargetBranch: ${GITCODE_TARGET_BRANCH}"
echo "gitcodePullRequestIid: ${GITCODE_PR_IID}"
git config --global core.compression 0

# sync && echo 3>/proc/sys/vm/drop_caches
# ipcrm -a

if [[ "$gitcodeTargetBranch"x = "dev10"x || "$gitcodeTargetBranch"x = "glt"x  || "$gitcodeTargetBranch"x = "iud_dev"x ]]; then
    echo "skip $gitcodeTargetBranch branch gate"
    exit 0
fi

function prepare_deps() {
    mkdir -p ${WORKSPACE}/dependency/cmake

    if [ "$(uname -m)" = "aarch64" ]; then
        tar -xf /cmake-3.19.5-Linux-aarch64.tar.gz -C ${WORKSPACE}/dependency/cmake/ --strip-components 1
    else
        tar -xf /cmake-3.19.5-Linux-x86_64.tar.gz -C ${WORKSPACE}/dependency/cmake/ --strip-components 1
    fi

    export CMAKEHOME=/usr1/build/workspace/dependency/cmake
    export LD_LIBRARY_PATH=$CMAKEHOME/lib:$LD_LIBRARY_PATH
    export PATH=$CMAKEHOME/bin:$PATH

    echo "export CMAKEHOME=/usr1/build/workspace/dependency/cmake" >> /opt/envfile
    echo "export CMAKEHOME=export PATH=$CMAKEHOME/bin:$PATH" >> /opt/envfile
}

function download_source_from_gitcode() {
    repo=$1
    branch=$2
    target_dir=$3
    echo "download source [${repo}], branch [${branch}]"

    a=0
    flag=0
    while [ $a -lt 3 ]; do
        echo "$a"
        rm -rf ${WORKSPACE}/${target_dir}
        timeout 120 git clone ${repo} -b ${branch} "${WORKSPACE}/${target_dir}"
        if [[ $? == 0 ]]; then
            flag=1
            break
        fi
        a=$(expr $a + 1)
    done

    if [[ $flag == 0 ]]; then
        echo "clone ${target_dir} failed!"
        exit 1
    fi
}

function download_source() {
    cd ${WORKSPACE}
    download_source_from_gitcode ${server_repo} ${gitcodeTargetBranch} openGauss-lite
}

function merge_source_code() {
    cd ${WORKSPACE}/openGauss-lite
    git config --global user.email "570157209@qq.com"
    git config --global user.name "l1azzzy"
    git rev-parse --is-inside-work-tree
    git config remote.origin.url ${server_repo}
   # git fetch --tags --force --progress origin refs/merges-requests/${gitcodePullRequestIid}/merge:refs/merges-requests/${gitcodePullRequestIid}/merge
   # git checkout -b refs/merges-requests/${gitcodePullRequestIid}/merge refs/merges-requests/${gitcodePullRequestIid}/merge
    git fetch origin refs/merge-requests/${gitcodePullRequestIid}/head:refs/merge-requests/${gitcodePullRequestIid}/head
    git merge --no-verify refs/merge-requests/${gitcodePullRequestIid}/head --no-edit
}

function download_binarylibs() {
    cd ${WORKSPACE} && rm -rf openGauss-third_party_binarylibs*

    echo "downing binarylibs--------------------"
    BINARYLIBS_NAME_CENTOS_X86=openGauss-third_party_binarylibs_Centos7.6_x86_64
    BINARYLIBS_NAME_OPENEULER_X86=openGauss-third_party_binarylibs_openEuler_x86_64
    BINARYLIBS_NAME_OPENEULER_ARM=openGauss-third_party_binarylibs_openEuler_arm
    # get 3rd of each platform
    os_name=$(
        source /etc/os-release
        echo $ID
    )
    cpu_arc=$(uname -p)
    binarylibs_file=""
    if [[ "$os_name"x = "centos"x ]] && [[ "$cpu_arc"x = "x86_64"x ]]; then
        binarylibs_file=$BINARYLIBS_NAME_CENTOS_X86
    elif [[ "$os_name"x = "euleros"x ]] && [[ "$cpu_arc"x = "aarch64"x ]]; then
        binarylibs_file=$BINARYLIBS_NAME_OPENEULER_ARM
    elif [[ "$os_name"x = "openEuler"x ]] && [[ "$cpu_arc"x = "aarch64"x ]]; then
        binarylibs_file=$BINARYLIBS_NAME_OPENEULER_ARM
    elif [[ "$os_name"x = "openEuler"x ]] && [[ "$cpu_arc"x = "x86_64"x ]]; then
        binarylibs_file=$BINARYLIBS_NAME_OPENEULER_X86
    elif [[ "$os_name"x = "asianux"x ]] && [[ "$cpu_arc"x = "x86_64"x ]]; then
        binarylibs_file=$BINARYLIBS_NAME_OPENEULER_X86
    elif [[ "$os_name"x = "asianux"x ]] && [[ "$cpu_arc"x = "aarch64"x ]]; then
        binarylibs_file=$BINARYLIBS_NAME_OPENEULER_ARM
    else
        echo "Not support this platfrom: ${os_name}_${cpu_arc}"
        exit 1
    fi
    if [[ "$gitcodeTargetBranch"x = "master"x ]] && [[ "$binarylibs_file"x = ""x ]]; then
        echo "Not found binarylibs of platfrom: ${os_name}_${cpu_arc}"
        exit 1
    fi
    echo "Build openGauss user third-party_binarylibs: ${binarylibs_file}"
    
    binarylibs_full=""
    set -e
    if [[ "$gitcodeTargetBranch"x = "2.0.0"x ]]; then
        binarylibs_full=/mnt/3rd/gcc7.3/2.0.0/openGauss-third_party_binarylibs.tar.gz
    elif [[ "$gitcodeTargetBranch"x = "3.0.0"x ]]; then
        binarylibs_full=/mnt/3rd/gcc7.3/3.0.0/${binarylibs_file}-3.0.3.tar.gz
    elif [[ "$gitcodeTargetBranch"x = "5.0.0"x ]]; then
        binarylibs_full=/mnt/3rd/gcc7.3/5.0.0/${binarylibs_file}.tar.gz
    elif [[ "$gitcodeTargetBranch"x = "5.1.0"x || "$gitcodeTargetBranch"x = "dev_board"x ]]; then
        binarylibs_full=/mnt/3rd/5.1.0/${binarylibs_file}.tar.gz
    elif [[ "$gitcodeTargetBranch"x = "6.0.0"x || "$gitcodeTargetBranch"x = "6.0.5"x ]]; then
        binarylibs_full=/mnt/3rd/6.0.0/${binarylibs_file}.tar.gz
    elif [[ "$gitcodeTargetBranch"x = "6.0.0_tag"x || "$gitcodeTargetBranch"x = "tp_poc"x || "$gitcodeTargetBranch"x = "datavec_poc"x ]]; then
        binarylibs_full=/mnt/3rd/6.0.0/${binarylibs_file}.tar.gz
    elif [[ "$gitcodeTargetBranch"x = "master"x || "$gitcodeTargetBranch"x = "dev"x || "$gitcodeTargetBranch"x = "7.0.0-RC3"x ]]; then
        binarylibs_full=/mnt/3rd/master/${binarylibs_file}.tar.gz
    elif [[ "$gitcodeTargetBranch"x = "7.0.0-RC1"x ]]; then
        binarylibs_full=/mnt/3rd/7.0.0-RC1/${binarylibs_file}.tar.gz
    elif [[ "$gitcodeTargetBranch"x = "7.0.0-RC2"x || "$gitcodeTargetBranch"x = "dev"x ]]; then
        binarylibs_full=/mnt/3rd/master/${binarylibs_file}.tar.gz
    elif [[ "$gitcodeTargetBranch"x = "7.0.0"x ]]; then
        binarylibs_full=/mnt/3rd/master/${binarylibs_file}.tar.gz
    else
        echo "ERROR: $gitcodeTargetBranch branch not found"
    fi

    if [ "${gitcodePullRequestIid}" == "10353" ]; then
        binarylibs_full=/mnt/3rd/upgrade1214/${binarylibs_file}.tar.gz
    fi

    set +e
    cp ${binarylibs_full} ${WORKSPACE}/openGauss-third_party_binarylibs.tar.gz
    #wget https://download-opengauss.osinfra.cn/archive_test/7.0.0/binarylibs/${binarylibs_file}.tar.gz -O ${WORKSPACE}/openGauss-third_party_binarylibs.tar.gz -q

    cd ${WORKSPACE}
    mkdir -p ${WORKSPACE}/openGauss-third_party_binarylibs
    tar -zxf ${WORKSPACE}/openGauss-third_party_binarylibs.tar.gz -C openGauss-third_party_binarylibs --strip-components 1
}

function lite_complie() {

    cd ${WORKSPACE}/openGauss-lite/build/script
    cmake --version
    chmod +x cmake_package_mini.sh
    sh cmake_package_mini.sh -3rd ${WORKSPACE}/openGauss-third_party_binarylibs -pkg server

    if [ $? -ne 0 ]; then
        echo "ERROR: server lit make compile failed!"
        exit 1
    fi
    echo "Success: server lite make compile success !!!"
    
    
}

function set_env() {
    if [[ "$gitcodeTargetBranch"x = "3.0.0"x ]]; then
    	export PATH=/data/cmake-3.19.5-Linux-x86_64/bin:$PATH
        export CMAKEROOT=/data/cmake-3.19.5-Linux-x86_64
        export LD_LIBRARY_PATH=$CMAKEROOT/lib:$LD_LIBRARY_PATH
    else
    export CMAKEROOT=/opt/install/cmake-3.28.4-linux-aarch64
    export LD_LIBRARY_PATH=$CMAKEROOT/lib:$LD_LIBRARY_PATH
    export PATH=$CMAKEROOT/bin:$PATH
    fi
}

function main() {
    prepare_deps
    set_env
    download_source
    merge_source_code
    download_binarylibs
    lite_complie
}

main "$@"