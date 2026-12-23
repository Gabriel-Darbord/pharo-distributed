"
I am the combiner of #injectByKey:into:combine:. The state starts from a copy of the zero, and need not be of the kind of the values.

	(DsFolder zero: 0 adding: [ :sum :each | sum + each size ] merging: [ :a :b | a + b ]) stateFor: 'four'
"
Class {
	#name : 'DsFolder',
	#superclass : 'DsCombiner',
	#instVars : [
		'zero',
		'adding',
		'merging'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'instance creation' }
DsFolder class >> zero: anObject adding: aBlock merging: anotherBlock [

	^ self new
		  setZero: anObject adding: aBlock distributedFunction merging: anotherBlock distributedFunction;
		  yourself
]

{ #category : 'combining' }
DsFolder >> add: aValue to: aState [

	^ adding value: aState value: aValue
]

{ #category : 'combining' }
DsFolder >> merge: aState with: anotherState [

	^ merging value: aState value: anotherState
]

{ #category : 'initialization' }
DsFolder >> setZero: anObject adding: aFunction merging: anotherFunction [

	zero := anObject.
	adding := aFunction.
	merging := anotherFunction
]

{ #category : 'combining' }
DsFolder >> stateFor: aValue [

	^ adding value: zero copy value: aValue
]
