Extension { #name : 'AbstractUnixPlatform' }

{ #category : '*Distributed' }
AbstractUnixPlatform >> distributedSystem [
	"What the library needs from this system."

	^ DsUnixSystem new
]
