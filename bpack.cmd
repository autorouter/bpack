@echo off
rem Starts bpack in its container on Windows: Docker or Podman. Builds the container if it isn't there yet, or if an
rem update of bpack needs a new one.
rem BPACK_ENGINE (docker or podman) and BPACK_IMAGE (a container that is there already) replace the defaults.
setlocal
for %%I in ("%~dp0.") do set "ROOT=%%~fI"
set "ENGINE=%BPACK_ENGINE%"
if defined ENGINE goto image
docker info >nul 2>&1 && set "ENGINE=docker"
if defined ENGINE goto image
podman info >nul 2>&1 && set "ENGINE=podman"
if defined ENGINE goto image
echo bpack: Docker or Podman is needed and must be running. 1>&2
echo Start Docker Desktop or Podman Desktop and try again, or install one of them: 1>&2
echo   https://podman-desktop.io or https://www.docker.com/products/docker-desktop 1>&2
exit /b 69
:image
set "IMAGE=%BPACK_IMAGE%"
if defined IMAGE goto run
set "TAG="
set /p TAG=<"%ROOT%\container\version"
set "IMAGE=localhost/bpack:%TAG%"
"%ENGINE%" image inspect "%IMAGE%" >nul 2>&1
if not errorlevel 1 goto run
echo bpack: Preparing the container. This takes several minutes, but only once. 1>&2
"%ENGINE%" build --tag "%IMAGE%" --file "%ROOT%\container\Containerfile" "%ROOT%" 1>&2
if errorlevel 1 goto failed
echo bpack: The container is ready. 1>&2
goto run
:failed
echo bpack: The container could not be prepared, see above. bpack needs the internet for this and about 1>&2
echo 3 GB of free disk space. Then start the same command again. 1>&2
exit /b 69
:run
rem only these commands talk to autorouter, formats are printed without network
set "MODE=--network=none"
if /i "%~1"=="login" set "MODE=-it"
if /i "%~1"=="routes" set "MODE="
if /i "%~1"=="flights" set "MODE="
if /i "%~1"=="fetch" set "MODE="
"%ENGINE%" run --rm %MODE% --env BPACK_API --volume "%ROOT%:/work" "%IMAGE%" %*
exit /b %ERRORLEVEL%
