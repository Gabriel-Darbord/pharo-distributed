Extension { #name : 'String' }

{ #category : '*Distributed' }
String >> distributedHash [

	^ self class stringHash: self initialHash: 0
]
