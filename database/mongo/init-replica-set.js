const replicaSetName = "rs0";
const memberHost = "mongodb:27017";

let config;
try {
  config = rs.conf();
} catch (error) {
  if (error.code !== 94 && error.codeName !== "NotYetInitialized") {
    throw error;
  }

  const result = rs.initiate({
    _id: replicaSetName,
    members: [{ _id: 0, host: memberHost }],
  });
  if (result.ok !== 1) {
    throw new Error("Failed to initiate MongoDB replica set rs0");
  }
  config = rs.conf();
}

if (
  config._id !== replicaSetName
  || config.members.length !== 1
  || config.members[0].host !== memberHost
) {
  throw new Error("MongoDB replica set configuration does not match rs0 at mongodb:27017");
}

const deadline = Date.now() + 60000;
while (Date.now() < deadline) {
  let status;
  try {
    status = rs.status();
  } catch (error) {
    if (error.code !== 94 && error.codeName !== "NotYetInitialized") {
      throw error;
    }
    sleep(1000);
    continue;
  }

  if (status.set === replicaSetName && status.myState === 1) {
    print("MongoDB replica set rs0 is primary at mongodb:27017");
    quit(0);
  }
  sleep(1000);
}

throw new Error("MongoDB replica set rs0 did not become primary within 60 seconds");
