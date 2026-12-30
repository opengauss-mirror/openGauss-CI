docker_image_name=opengauss-ci-x86:build-centos-x86-1.0.0
dockerfile=Dockerfile
docker build --no-cache -t ${docker_image_name} -f ./${dockerfile} .
docker tag ${docker_image_name} swr.cn-north-4.myhuaweicloud.com/opengauss-ci/${docker_image_name}


docker_image_name=opengauss-ci-arm:build-openeuler2003-arm-1.0.0
dockerfile=Dockerfile
docker build --no-cache -t ${docker_image_name} -f ./${dockerfile} .
docker tag ${docker_image_name} swr.cn-north-4.myhuaweicloud.com/opengauss-ci/${docker_image_name}


docker_image_name=opengauss-ci-x86:build-openeuler2003-x86-1.0.0
dockerfile=Dockerfile
docker build --no-cache -t ${docker_image_name} -f ./${dockerfile} .
docker tag ${docker_image_name} swr.cn-north-4.myhuaweicloud.com/opengauss-ci/${docker_image_name}

docker_image_name=opengauss-ci-arm:build-openeuler2203-arm-1.0.0
dockerfile=Dockerfile
docker build --no-cache -t ${docker_image_name} -f ./${dockerfile} .
docker tag ${docker_image_name} swr.cn-north-4.myhuaweicloud.com/opengauss-ci/${docker_image_name}


docker_image_name=opengauss-ci-x86:build-openeuler2203-x86-1.0.0
dockerfile=Dockerfile
docker build --no-cache -t ${docker_image_name} -f ./${dockerfile} .
docker tag ${docker_image_name} swr.cn-north-4.myhuaweicloud.com/opengauss-ci/${docker_image_name}


docker_image_name=opengauss-ci-arm:build-openeuler2403-arm-1.0.0
dockerfile=Dockerfile
docker build --no-cache -t ${docker_image_name} -f ./${dockerfile} .
docker tag ${docker_image_name} swr.cn-north-4.myhuaweicloud.com/opengauss-ci/${docker_image_name}


docker_image_name=opengauss-ci-x86:build-openeuler2403-x86-1.0.0
dockerfile=Dockerfile
docker build --no-cache -t ${docker_image_name} -f ./${dockerfile} .
docker tag ${docker_image_name} swr.cn-north-4.myhuaweicloud.com/opengauss-ci/${docker_image_name}



