Extension { #name : 'SortFunction' }

{ #category : '*Distributed' }
SortFunction >> distributedCopy: aBlock [
	"Answer a copy of me that holds what the block answers for each part of me."

	| copy |
	copy := self copy.
	self distributedParts doWithIndex: [ :each :index | copy instVarAt: index put: (aBlock value: each) ].
	^ copy
]

{ #category : '*Distributed' }
SortFunction >> distributedFunction [
	"The blocks in me take the values of their variables now. Signal DsNotSendable when a worker could not run one of them."

	^ DsBlockSnapshot new valueOf: self
]

{ #category : '*Distributed' }
SortFunction >> distributedParts [
	"Answer what I hold: other functions, blocks, selectors, a direction."

	^ (1 to: self class instSize) collect: [ :index | self instVarAt: index ]
]
