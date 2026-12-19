#!/bin/sh
# Smoke test for a built image. CI runs it inside every image before publishing it:
#   docker run --rm -v "$PWD/tests:/tests:ro" <image> sh /tests/smoke.sh <PHP version> [base|cloud]
set -eu

php_version=$1
variant=${2:-base}

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

run() {
    echo "+ $*"
    "$@" > /dev/null || fail "$*"
}

actual=$(php -r 'echo PHP_MAJOR_VERSION, ".", PHP_MINOR_VERSION;')
[ "$actual" = "$php_version" ] || fail "expected PHP $php_version, got $actual"

# pcov, redis and Xdebug don't build on PHP 8.6 yet
case $php_version in
    8.6) all_extensions=false ;;
    *) all_extensions=true ;;
esac

modules=$(php -m)
extensions="bcmath exif gd gmp intl mbstring mongodb pcntl pdo_mysql pdo_pgsql pgsql sockets zip"
[ "$all_extensions" = false ] || extensions="$extensions pcov redis"
for ext in $extensions 'Zend OPcache'; do
    printf '%s\n' "$modules" | grep -qixF "$ext" || fail "extension $ext is not loaded"
done
php -r 'exit(extension_loaded("xdebug") ? 1 : 0);' || fail "xdebug is loaded by default"
[ "$all_extensions" = false ] || run php -dzend_extension=xdebug -r 'exit(extension_loaded("xdebug") ? 0 : 1);'

run composer --version
run composer normalize --help
run phpunit --version
run phpcov --version
run phpstan --version
run pint --version
run php-cs-fixer --version
run phpcs --version
run phpcbf --version
run phpmd --version
run phpcpd --version
run composer-unused --version
run composer-require-checker --version
run security-checker --help
run envoy -v
run vapor --version
run dep --version
run laravel --version
# the Laravel Cloud CLI is installed on PHP 8.4 and newer only
case $php_version in
    8.2 | 8.3) ! command -v cloud > /dev/null || fail "cloud is installed on PHP $php_version" ;;
    *) run cloud --version ;;
esac
run node --version
run npm --version
run yarn --version
run pnpm --version
run gh --version
run glab --version
run mago --version
# Pun is installed on PHP 8.3 and newer only
case $php_version in
    8.2) ! command -v pun > /dev/null || fail "pun is installed on PHP $php_version" ;;
    *) run pun --version ;;
esac
run aws --version
run mariadb --version
run psql --version
run git --version
run jq --version
run yq --version
run envsubst --version
run bash --version

if [ "$variant" = cloud ]; then
    run docker --version
    run docker buildx version
    run docker compose version
    run kubectl version --client
    run helm version
    run tofu version
    run terraform version
    run gcloud version
    run gke-gcloud-auth-plugin --version
    run firebase --version
fi

# A small project: install from Packagist, run its tests (with pcov coverage where pcov is installed), install from npm
cp -R /tests/fixture /tmp/fixture
cd /tmp/fixture
run composer install --no-interaction --no-progress
if [ "$all_extensions" = true ]; then
    report=$(phpunit --bootstrap vendor/autoload.php --coverage-filter src --coverage-text tests) || {
        printf '%s\n' "$report"
        fail "phpunit"
    }
    printf '%s\n' "$report" | grep -q 'Lines:' || {
        printf '%s\n' "$report"
        fail "phpunit printed no coverage report"
    }
else
    # no coverage driver
    run phpunit --bootstrap vendor/autoload.php tests
fi
run npm ci --no-audit --no-fund
run node -e 'require("picocolors")'

echo "OK: PHP $actual, $variant"
