LOG=/tmp/gerrit-installer.log
[ ! -f $LOG ] || chmod a+rw $LOG
echo "Using log file $LOG"

GROUP_ID=$(/usr/bin/getent group $GROUP | cut -d ':' -f 3 2>> $LOG || true)
if [ "$GROUP_ID" == "" ]
then
  echo -n "Creating $GROUP group ... "
  groupadd $GROUP >> $LOG 2>> $LOG
  [ $? != 0 ] && echo "FAILED" && exit 1
  GROUP_ID=$(/usr/bin/getent group $GROUP | cut -d ':' -f 3 2>> $LOG || true)
  echo "DONE"
fi

USER_PASSWD=$(/usr/bin/getent passwd $USER 2>> $LOG || true)
if [ "$USER_PASSWD" == "" ]
then
  echo -n "Creating $USER user ... "
  useradd $USER -M -g $GROUP_ID -d $GERRIT_SITE >> $LOG 2>> $LOG
  [ $? != 0 ] && echo "FAILED" && exit 1
  echo "DONE"
fi


echo -n "Checking Java version ... "
JAVA_VERSION=$(java -version 2>&1 | head -n 1 | grep -oE '[0-9]+(\.[0-9]+)*' | head -n 1)
[ $? != 0 ] && echo -e "NOT FOUND\nPlease install Java 21 or later and try again" && exit 2

IFS='.' read -r VERSION JAVA_MINOR JAVA_PATCH JAVA_FIX <<< "$JAVA_VERSION
export JAVA_MINOR="${JAVA_MINOR:-0}"
export JAVA_PATCH="${JAVA_PATCH:-0}"
export JAVA_FIX="${JAVA_FIX:-0}"

echo "$VERSION"
test "$VERSION" "<" "21" && echo "ERROR: Java 21 or later is required by Gerrit" && exit 3

echo -n "Checking for Java4Shell (CVE-2026-114938) fix: $JAVA_VERSION >= 21.0.13.1 ..."
test $VERSION -le 21 && test $JAVA_MINOR -le 0 && test $JAVA_PATCH -le 13 && $JAVA_FIX -le 1 && \
  echo "**FAILED: Upgrade Java to 21.0.13.1 or later**" && exit 4

# Script is invoked even before upgrade, we need to stop Gerrit if active
GERRIT_PID=$(ps -o pid,command -u $USER | grep gerrit | awk '{print $1}')
if [ "$GERRIT_PID" != "" ]
then
  echo -n "Stopping Gerrit (pid=$GERRIT_PID) ... "
  if [ -e /etc/init.d/gerrit ]
  then
    /etc/init.d/gerrit stop >> $LOG 2>> $LOG
    [ $? != 0 ] && echo "FAILED" && exit 1
    echo "DONE"
  else
    echo "Cannot locate init.d script for Gerrit" | tee -a $LOG
    echo "Please stop Gerrit (pid=$GERRIT_PID) manually and try the installation again" | tee -a $LOG
    echo "FAILED" && exit 1
  fi
fi

exit 0
