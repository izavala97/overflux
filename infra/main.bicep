targetScope = 'resourceGroup'

param clientLocation string = 'centralus'
param serverLocation string = 'mexicocentral'

var tags = {
  environment: 'prod'
  managedBy: 'bicep'
}

resource client 'Microsoft.Web/staticSites@2024-11-01' = {
  name: 'swa-overflux-prod'
  location: clientLocation
  tags: union(tags, { project: 'overflux' })
  sku: {
    name: 'Free'
    tier: 'Free'
  }
  properties: {
    allowConfigFileUpdates: false
  }
}

resource environment 'Microsoft.App/managedEnvironments@2025-01-01' = {
  name: 'cae-kulcan-games-prod'
  location: serverLocation
  tags: union(tags, { project: 'kulcan-games' })
  properties: {
    workloadProfiles: [
      {
        name: 'Consumption'
        workloadProfileType: 'Consumption'
      }
    ]
  }
}

// Bootstrap only. The initial image is not the game and has no public route.
resource room 'Microsoft.App/containerApps@2025-01-01' = {
  name: 'ca-overflux-prod'
  location: serverLocation
  tags: union(tags, { project: 'overflux' })
  properties: {
    environmentId: environment.id
    workloadProfileName: 'Consumption'
    configuration: {
      activeRevisionsMode: 'Single'
      ingress: {
        external: false
        allowInsecure: false
        targetPort: 80
        transport: 'auto'
      }
    }
    template: {
      containers: [
        {
          name: 'server'
          image: 'mcr.microsoft.com/azuredocs/containerapps-helloworld@sha256:e9b3e7c34664c7cffd7144864b0e4eec369bfde80068f9095dc63b37058bec48'
          resources: {
            cpu: json('0.25')
            memory: '0.5Gi'
          }
        }
      ]
      scale: {
        minReplicas: 0
        maxReplicas: 1
      }
    }
  }
}

output clientHostname string = client.properties.defaultHostname
output roomId string = room.id
