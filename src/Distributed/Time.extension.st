Extension { #name : 'Time' }

{ #category : '*Distributed' }
Time >> distributedHash [

	^ self asSeconds hash
]
