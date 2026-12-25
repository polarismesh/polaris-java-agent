#!/bin/bash

set -e


if [ $# -gt 0 ]; then
  subdir="$1"
fi

# workdir root
agent_version=$(xmllint --xpath "//*[local-name()='project']/*[local-name()='properties']/*[local-name()='revision']/text()" ../../pom.xml)
echo "${agent_version}" > version.txt

cd ../..
workdir=$(pwd)
echo "workdir is ${workdir}"

docker_repository="${DOCKER_REPOSITORY}"
if [[ "${docker_repository}" == "" ]]; then
    docker_repository="polarismesh"
fi

#arch_list=( "amd64" "arm64" )
arch_list=( "amd64" )
platforms=""

for arch in ${arch_list[@]}; do
    platforms+="linux/${arch},"
done

echo "${platforms}"
platforms=${platforms%?}

#this script must be run after build.sh
pushd "polaris-agent-examples"
docker_files=$(find ./ | grep -w "Dockerfile")
for docker_file in ${docker_files}; do
  if [ -z $subdir ] || [[ ${docker_file} = "./${subdir}"* ]]; then
    folder_name=${docker_file%/*}
    pushd "${folder_name}/"
    repo_name=$(xmllint --xpath "//*[local-name()='project']/*[local-name()='artifactId']/text()" pom.xml)
 
    echo "current is $(pwd)"

    dir_name=${folder_name##*/} 
  
    cp Dockerfile Dockerfile-${dir_name}

    filename=$(find ./target -maxdepth 1 -name "*.jar" | grep -v "javadoc" | grep -v "sources" | head -n 1)
    if [ -z "${filename}" ]; then
      echo "jar file not found"
      exit 1
    fi
    echo "jar file path is ${filename}"

    version=$(xmllint --xpath "//*[local-name()='project']/*[local-name()='version']/text()" pom.xml 2>/dev/null || true)
    if [ -z "${version}" ]; then
          version="${agent_version}"
          echo "version not defined in pom.xml, use agent version ${version}"
    fi

    filename=${filename##*/}
    echo "jar sub file path is ${filename}, version is ${version}"

    if [ `grep -c "java_version" Dockerfile` -gt 0 ]
    then
      docker_tag="${version}-java8"
      echo "docker repository java8: ${docker_repository}/${repo_name}, tag : ${docker_tag}"
      docker buildx build -f Dockerfile-${dir_name} --no-cache -t ${docker_repository}/${repo_name}:${docker_tag}  --build-arg file_name=${filename} --build-arg java_version=8 --platform ${platforms} --push ./

      docker_tag="${version}-java11"
      echo "docker repository java11: ${docker_repository}/${repo_name}, tag : ${docker_tag}"
      docker buildx build -f Dockerfile-${dir_name} --no-cache -t ${docker_repository}/${repo_name}:${docker_tag}  --build-arg file_name=${filename} --build-arg java_version=11 --platform ${platforms} --push ./

      docker_tag="${version}-java17"
      echo "docker repository java17: ${docker_repository}/${repo_name}, tag : ${docker_tag}"
      docker buildx build -f Dockerfile-${dir_name} --no-cache -t ${docker_repository}/${repo_name}:${docker_tag}  --build-arg file_name=${filename} --build-arg java_version=17 --platform ${platforms} --push ./
    else
      docker_tag="${version}-java17"
      echo "docker repository java17: ${docker_repository}/${repo_name}, tag : ${docker_tag}"
      docker buildx build -f Dockerfile-${dir_name} --no-cache -t ${docker_repository}/${repo_name}:${docker_tag}  --build-arg file_name=${filename} --platform ${platforms} --push ./
    fi

    rm -f Dockerfile-${dir_name}
    popd
  fi
done
popd
