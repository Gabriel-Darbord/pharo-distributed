Extension { #name : 'Point' }

{ #category : '*Distributed' }
Point >> distributedHash [

	^ (self x distributedHash + self y distributedHash) hashMultiply
]
