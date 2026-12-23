Extension { #name : 'Object' }

{ #category : '*Distributed' }
Object >> distributedFunction [
	"Answer what a worker can use in my place, for an object given where a block is expected: a block, a selector, a sort function."

	^ self
]

{ #category : '*Distributed' }
Object >> distributedHash [
	"Answer a number that is the same in every image for equal objects. Partitions are cut by it. The hash of many classes depends on where an object is in memory, so I must be defined for each class whose instances are keys."

	DsError signal: (String streamContents: [ :stream |
				 stream
					 print: self class;
					 nextPutAll: ' cannot be a key: define #distributedHash in it, from the #distributedHash of what #= compares' ])
]

{ #category : '*Distributed' }
Object >> distributedLabel [
	"Answer how a plan shows me."

	^ self printString
]
