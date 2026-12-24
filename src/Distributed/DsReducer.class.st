"
I am the combiner of #reduceByKey:. The state is a value like the others: the block makes one value of two.

	(DsReducer block: [ :a :b | a max: b ]) add: 3 to: 5
"
Class {
	#name : 'DsReducer',
	#superclass : 'DsCombiner',
	#instVars : [
		'block'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'instance creation' }
DsReducer class >> block: aBlockOrSelector [

	^ self new
		  setBlock: aBlockOrSelector distributedFunction;
		  yourself
]

{ #category : 'combining' }
DsReducer >> add: aValue to: aState [

	^ block value: aState value: aValue
]

{ #category : 'combining' }
DsReducer >> merge: aState with: anotherState [

	^ block value: aState value: anotherState
]

{ #category : 'initialization' }
DsReducer >> setBlock: aFunction [

	block := aFunction
]

{ #category : 'combining' }
DsReducer >> stateFor: aValue [

	^ aValue
]

{ #category : 'combining' }
DsReducer >> statePairFor: aPair [

	^ aPair
]
