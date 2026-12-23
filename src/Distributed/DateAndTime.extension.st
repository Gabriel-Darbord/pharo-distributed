Extension { #name : 'DateAndTime' }

{ #category : '*Distributed' }
DateAndTime >> distributedHash [

	^ self asSeconds hash
]
