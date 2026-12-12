#this script will expose the podman network to host ( Podman Network [rootless] runs on its own namespace and it cannot be accessed by host ] 
#!/bin/bash
# Open the door from host to labnet. Run: sudo ~/lab-door-up.sh
echo "Read the comment before proceding"
set -e
ANCHOR=deb #first create a dummy container and replace deb with your container name
USER_UID=$(id -u user) # add your user name example : USER_UID=$(id -u your-user-name)

# Read the anchor's PID as user (rootless containers belong to user, not root)
RK=$(sudo -u user XDG_RUNTIME_DIR=/run/user/$USER_UID podman inspect -f '{{.State.Pid}}' "$ANCHOR" 2>/dev/null || echo 0) # remove the first user (sudo -u your-user-name)
if [ "$RK" = "0" ] || [ ! -e /proc/$RK/ns/net ]; then
  echo "Anchor '$ANCHOR' is not running. Start it first: podman start $ANCHOR"
  exit 1
fi

ip link del vh-host 2>/dev/null || true       # remove a stale door from an old PID

ip link add vh-host type veth peer name vh-ns # create the cable
ip link set vh-ns netns "$RK"                 # move one end into labnet
ip addr add 10.50.0.1/30 dev vh-host          # host side
ip link set vh-host up

nsenter -t "$RK" -n ip addr add 10.50.0.2/30 dev vh-ns   # labnet side
nsenter -t "$RK" -n ip link set vh-ns up
nsenter -t "$RK" -n sysctl -qw net.ipv4.ip_forward=1     # let labnet forward

ip route replace 10.0.0.0/24 via 10.50.0.2 dev vh-host src 10.50.0.1
echo "Door open. labnet 10.0.0.0/24 reachable (namespace PID $RK)."
echo "Now you can directly ping the podman container IP"
#Check the image in this folder
