Extension { #name : 'Boolean' }

{ #category : '*Distributed' }
Boolean >> distributedHash [

	^ self asBit + 2
]
