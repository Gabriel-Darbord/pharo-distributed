Extension { #name : 'Number' }

{ #category : '*Distributed' }
Number >> distributedHash [
	"Pharo makes the hash of a number from its value, the same for 1 and 1.0."

	^ self hash
]
